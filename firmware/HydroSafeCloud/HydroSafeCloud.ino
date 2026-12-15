#include <Arduino.h>
#include <Wire.h>
#include <Preferences.h>
#include <WiFi.h>
#include <hd44780.h>
#include <hd44780ioClass/hd44780_I2Cexp.h>
#include <driver/gpio.h>
#include <esp_timer.h>
#include <cmath>
#include <cstdlib>
#include <cctype>

constexpr uint8_t TRIG_PIN=26, ECHO_PIN=27, FLOW_PIN=33;
constexpr uint8_t SDA_PIN=21, SCL_PIN=22, PUMP_PIN=23;
constexpr bool AUTO_ON_BOOT=true;
// Acuan pengujian terakhir. Ukur ulang jika posisi sensor/wadah berubah.
constexpr float DEFAULT_EMPTY_CM=21.4f;
// Penuh untuk pengujian = jarak permukaan 5 cm dari sensor; bukan hasil ukur toren akhir.
constexpr float DEFAULT_FULL_CM=5.0f;

// BEGIN PORTABLE CONTROL
// Ambang aliran dan waktu ini nilai awal pengujian, belum kalibrasi debit.
constexpr float LEVEL_ON=10.0f, LEVEL_OFF=97.0f;
constexpr uint32_t FLOW_WINDOW_MS=1000, FLOW_STARTUP_MS=5000;
constexpr uint32_t FLOW_LOSS_MS=3000;
constexpr uint32_t MANUAL_TEST_MS=3000, SENSOR_STALE_MS=1500;
constexpr uint64_t MIN_FLOW_PULSES=3;
constexpr uint8_t GOOD_FLOW_WINDOWS=2;

enum class Fault : uint8_t { NONE, SENSOR, NO_FLOW, FLOW_LOST };
enum class StopReason : uint8_t { NONE, USER, FULL, TEST_END, FAULT };

bool validDistance(float cm) {
  return std::isfinite(cm) && cm>=2.0f && cm<=400.0f;
}
bool validCalibration(float empty, float full) {
  return validDistance(empty) && validDistance(full) && empty-full>2.0f;
}
float levelFromDistance(float cm, float empty, float full) {
  if (!validDistance(cm) || !validCalibration(empty,full)) return NAN;
  float value=100.0f*(empty-cm)/(empty-full);
  return value<0 ? 0 : (value>100 ? 100 : value);
}

class PumpControl {
 public:
  bool on=false, automatic=false, flowConfirmed=false;
  Fault fault=Fault::NONE;
  StopReason stopped=StopReason::NONE;
  uint32_t startedMs=0, flowWindowMs=0, lastGoodFlowMs=0;
  uint64_t flowBase=0;
  uint8_t goodWindows=0;

  void stop() {
    on=false; automatic=false; timedTest=false; stopped=StopReason::USER;
  }
  void clearFault() {
    stop(); fault=Fault::NONE; stopped=StopReason::NONE;
    flowConfirmed=false; goodWindows=0;
  }
  bool enableAuto(bool ready) {
    if (on || fault!=Fault::NONE || !ready) return false;
    automatic=true; stopped=StopReason::NONE;
    return true;
  }
  bool manualTest(uint32_t now, uint64_t count, bool fresh, float level) {
    if (on || fault!=Fault::NONE || !fresh ||
        (std::isfinite(level) && level>=LEVEL_OFF)) return false;
    automatic=false;
    beginRun(now,count);
    timedTest=true;
    return true;
  }
  bool startManual(uint32_t now, uint64_t count, float level) {
    if (fault!=Fault::NONE || !std::isfinite(level) || level>=LEVEL_OFF) return false;
    if (!on || timedTest) beginRun(now,count);
    automatic=false;
    return true;
  }
  bool resumeAuto(uint32_t now, uint64_t count, float level) {
    if (fault!=Fault::NONE || !std::isfinite(level)) return false;
    if (!on) return enableAuto(true);
    if (level>=LEVEL_OFF) {
      stop();
      stopped=StopReason::FULL;
    } else if (timedTest) {
      beginRun(now,count);
    }
    automatic=true;
    return true;
  }
  void tick(uint32_t now, bool fresh, float level, uint64_t count) {
    if (!on) {
      if (automatic && fault==Fault::NONE && fresh &&
          std::isfinite(level) && level<LEVEL_ON) beginRun(now,count);
      return;
    }
    if (!fresh || (!timedTest && !std::isfinite(level))) {
      trip(Fault::SENSOR); return;
    }
    if (std::isfinite(level) && level>=LEVEL_OFF) {
      on=false; stopped=StopReason::FULL; return;
    }
    const uint32_t running=now-startedMs;
    if (timedTest) {
      if (running>=MANUAL_TEST_MS) { on=false; stopped=StopReason::TEST_END; }
      return;
    }
    if (now-flowWindowMs>=FLOW_WINDOW_MS) {
      const uint64_t delta=count-flowBase;
      flowBase=count; flowWindowMs=now;
      if (delta>=MIN_FLOW_PULSES) {
        if (goodWindows<GOOD_FLOW_WINDOWS) ++goodWindows;
        if (goodWindows>=GOOD_FLOW_WINDOWS) flowConfirmed=true;
        if (flowConfirmed) lastGoodFlowMs=now;
      } else {
        goodWindows=0;
      }
    }
    if (running>=FLOW_STARTUP_MS && !flowConfirmed) {
      trip(Fault::NO_FLOW);
    } else if (flowConfirmed && now-lastGoodFlowMs>=FLOW_LOSS_MS) {
      trip(Fault::FLOW_LOST);
    }
  }
 private:
  bool timedTest=false;

  void beginRun(uint32_t now, uint64_t count) {
    on=true; startedMs=now; flowWindowMs=now; flowBase=count;
    lastGoodFlowMs=now; goodWindows=0; flowConfirmed=false;
    timedTest=false; stopped=StopReason::NONE;
  }
  void trip(Fault why) {
    on=false; automatic=false; fault=why; stopped=StopReason::FAULT;
  }
};
// END PORTABLE CONTROL

hd44780_I2Cexp lcd;
Preferences prefs;
bool lcdReady=false, storageReady=false, timerReady=false;
esp_timer_handle_t guardTimer=nullptr;
portMUX_TYPE controlMux=portMUX_INITIALIZER_UNLOCKED;
portMUX_TYPE flowMux=portMUX_INITIALIZER_UNLOCKED;
PumpControl control;
volatile uint64_t totalPulses=0;
float emptyCm=DEFAULT_EMPTY_CM, fullCm=DEFAULT_FULL_CM, filteredCm=NAN;
bool distanceReady=false, lastEchoValid=false;
uint32_t distanceStamp=0;
float readings[3]={};
uint8_t readingCount=0, readingIndex=0;
uint8_t missedEchoes=0;
unsigned long echoUs=0, lastSensorMs=0, lastReportMs=0, lastLcdMs=0;
uint64_t previousPulses=0;
float flowHz=0;
bool loggedOn=false, loggedAuto=false;
uint8_t loggedFault=0;
struct CalibrationRecord { uint32_t magic; float empty; float full; };
constexpr uint32_t CAL_MAGIC=0x48535032;
char serialLine[512]={};
uint16_t serialLength=0;
bool serialOverflow=false;

void ARDUINO_ISR_ATTR onPulse() {
  portENTER_CRITICAL_ISR(&flowMux);
  ++totalPulses;
  portEXIT_CRITICAL_ISR(&flowMux);
}
uint64_t readPulses() {
  portENTER_CRITICAL(&flowMux);
  uint64_t value=totalPulses;
  portEXIT_CRITICAL(&flowMux);
  return value;
}
bool freshLocked(uint32_t now) {
  return distanceReady && now-distanceStamp<=SENSOR_STALE_MS;
}
float levelLocked() {
  return levelFromDistance(filteredCm,emptyCm,fullCm);
}

// Tidak membaca I2C/Serial/flash di sini. Pengawas tetap bekerja saat loop sibuk.
void guardCallback(void*) {
  portENTER_CRITICAL(&controlMux);
  const uint32_t now=millis();
  const bool ready = freshLocked(now) && (control.on || lastEchoValid);
  control.tick(now,ready,levelLocked(),readPulses());
  gpio_set_level(static_cast<gpio_num_t>(PUMP_PIN),control.on?HIGH:LOW);
  portEXIT_CRITICAL(&controlMux);
}
const char* faultText(uint8_t code) {
  switch (static_cast<Fault>(code)) {
    case Fault::SENSOR: return "SENSOR JARAK";
    case Fault::NO_FLOW: return "TIDAK ADA ALIRAN";
    case Fault::FLOW_LOST: return "ALIRAN HILANG";
    default: return "TIDAK ADA";
  }
}
struct DashboardSample {
  float flowHz = 0.0f;
  uint64_t pulses = 0;
  uint32_t updatedMs = 0;
  bool ready = false;
};

DashboardSample dashboardSample;
portMUX_TYPE dashboardMux = portMUX_INITIALIZER_UNLOCKED;

void stopAll();
int makeTelemetry(char *json, size_t capacity) {
  portENTER_CRITICAL(&dashboardMux);
  const DashboardSample sample = dashboardSample;
  portEXIT_CRITICAL(&dashboardMux);

  if (!sample.ready || millis()-sample.updatedMs>4000UL) return 0;
  portENTER_CRITICAL(&controlMux);
  const bool fresh = freshLocked(millis());
  const float distanceCm = fresh ? filteredCm : NAN;
  const float levelPercent = fresh ? levelLocked() : NAN;
  const bool pumpOn = control.on;
  const bool automatic = control.automatic;
  const uint8_t fault = static_cast<uint8_t>(control.fault);
  portEXIT_CRITICAL(&controlMux);

  char distance[16] = "null";
  char level[16] = "null";
  if (std::isfinite(distanceCm)) {
    snprintf(distance, sizeof(distance), "%.2f", distanceCm);
  }
  if (std::isfinite(levelPercent)) {
    snprintf(level, sizeof(level), "%.1f", levelPercent);
  }


  const int length = snprintf(
    json, capacity,
    "{\"direct\":true,\"timedManual\":true,\"distanceCm\":%s,\"levelPercent\":%s,\"flowHz\":%.1f,\"pulses\":%llu,"
    "\"pumpOn\":%s,\"automatic\":%s,\"fault\":\"%s\"}",
    distance, level, sample.flowHz, static_cast<unsigned long long>(sample.pulses),
    pumpOn ? "true" : "false", automatic ? "true" : "false", faultText(fault)
  );
  return length>0 && size_t(length)<capacity ? length : 0;
}
#include "CloudLink.h"

void printWifiStatus() {
  Serial.printf("WiFi %s | HTTPS %d\n",WiFi.status()==WL_CONNECTED?"OK":"OFF",CloudLink::statusCode);
}

void stopAll() {
  portENTER_CRITICAL(&controlMux);
  control.stop();
  gpio_set_level(static_cast<gpio_num_t>(PUMP_PIN),LOW);
  portEXIT_CRITICAL(&controlMux);
}
void saveCalibration() {
  CalibrationRecord record={CAL_MAGIC,emptyCm,fullCm};
  if (!storageReady || prefs.putBytes("tank",&record,sizeof(record))!=sizeof(record))
    Serial.println("Simpan flash gagal; acuan hanya berlaku untuk sesi ini.");
  else Serial.println("Acuan tersimpan di memori ESP32.");
}
void showCalibration() {
  Serial.printf("Acuan kosong: %.2f cm | Acuan penuh: %.2f cm\n",emptyCm,fullCm);
  Serial.println(validCalibration(emptyCm,fullCm)?
    "Kalibrasi level valid.":
    "Level belum dikalibrasi: isi F <cm> hasil ukur atau rekam f pada batas penuh.");
}
void setReference(bool empty,float cm) {
  if (!validDistance(cm)) { Serial.println("Jarak acuan harus 2 sampai 400 cm."); return; }
  portENTER_CRITICAL(&controlMux);
  bool busy=control.on;
  if (!busy) control.stop();
  portEXIT_CRITICAL(&controlMux);
  if (busy) { Serial.println("Kirim 0 dahulu sebelum mengubah acuan."); return; }
  if (!empty && !validCalibration(emptyCm,cm)) {
    Serial.println("Jarak penuh harus lebih kecil >2 cm dari jarak kosong."); return;
  }
  portENTER_CRITICAL(&controlMux);
  if (empty) { emptyCm=cm; fullCm=NAN; }
  else fullCm=cm;
  portEXIT_CRITICAL(&controlMux);
  Serial.printf("Acuan %s: %.2f cm\n",empty?"KOSONG":"PENUH",cm);
  saveCalibration(); showCalibration();
}
void captureReference(bool empty) {
  uint32_t now=millis();
  portENTER_CRITICAL(&controlMux);
  bool busy=control.on;
  bool fresh=freshLocked(now) && lastEchoValid;
  float cm=filteredCm;
  if (!busy) control.stop();
  portEXIT_CRITICAL(&controlMux);
  if (busy) { Serial.println("Kirim 0 dahulu; acuan direkam saat pompa OFF."); return; }
  if (!fresh || readingCount<3) {
    Serial.println("Tunggu tiga pembacaan jarak valid, lalu ulangi."); return;
  }
  float low=fminf(readings[0],fminf(readings[1],readings[2]));
  float high=fmaxf(readings[0],fmaxf(readings[1],readings[2]));
  if (high-low>1.0f) { Serial.println("Jarak belum stabil. Ulangi saat permukaan diam."); return; }
  setReference(empty,cm);
}
void printHelp() {
  Serial.println("Serial Monitor 115200 baud; pilih Newline. Kirim satu perintah per baris.");
  Serial.println("0=STOP dan nonaktifkan AUTO | 1=tes manual 3 detik");
  Serial.println("E <cm>=isi jarak kosong | F <cm>=isi jarak penuh hasil ukur (titik desimal)");
  Serial.println("e=rekam kosong saat ini | f=rekam penuh saat ini. Mengubah kosong menghapus acuan penuh lama.");
  Serial.println("a=aktifkan kembali AUTO | c=hapus fault, tetap OFF | r=reset pulsa | ?=bantuan");
  Serial.println("Setelah konfigurasi, AUTO aktif saat boot setelah sensor siap. 0 membatalkan AUTO.");
  Serial.println("AUTO: <10% ON, >=97% OFF; di antaranya pertahankan kondisi.");
  Serial.println("Guard awal: 3 pulsa/window 1 detik, 2 window baik berurutan.");
  Serial.println("Jeda awal 5 detik; aliran hilang 3 detik => fault.");
  Serial.println("Belum ada kalibrasi liter. Jangan jalankan pompa tanpa air dan selang.");
}
void executeCommand(char* line) {
  if (!strcmp(line,"HS?")) { Serial.println("HS_CLOUD_V1"); return; }
  if (!strncmp(line,"HS!",3)) { CloudLink::configure(line+3); return; }
  while (std::isspace(static_cast<unsigned char>(*line))) ++line;
  if (!*line) return;
  char command=*line++;
  while (std::isspace(static_cast<unsigned char>(*line))) ++line;
  if (command=='E' || command=='F') {
    char* end=nullptr;
    float cm=std::strtof(line,&end);
    if (end==line) { Serial.println("Isi angka cm, misalnya E 21.4. F harus hasil ukur sendiri."); return; }
    while (std::isspace(static_cast<unsigned char>(*end))) ++end;
    if (*end || !std::isfinite(cm)) { Serial.println("Format angka salah. Pakai titik desimal."); return; }
    setReference(command=='E',cm); return;
  }
  if (*line) { Serial.println("Perintah tidak dikenali. Kirim ? untuk bantuan."); return; }
  if (command=='0') { stopAll(); Serial.println("STOP: pompa OFF, AUTO nonaktif."); }
  else if (command=='e') captureReference(true);
  else if (command=='f') captureReference(false);
  else if (command=='a' || command=='1') {
    portENTER_CRITICAL(&controlMux);
    uint32_t now=millis();
    bool fresh=freshLocked(now) && lastEchoValid;
    bool accepted=false;
    if (timerReady) {
      if (command=='a') accepted=control.enableAuto(fresh && validCalibration(emptyCm,fullCm));
      else accepted=control.manualTest(now,readPulses(),fresh,levelLocked());
    }
    gpio_set_level(static_cast<gpio_num_t>(PUMP_PIN),control.on?HIGH:LOW);
    portEXIT_CRITICAL(&controlMux);
    Serial.println(accepted?(command=='a'?"AUTO aktif.":"Tes manual maksimum 3 detik."):
      "Ditolak: cek jarak/kalibrasi, fault, timer, atau pompa masih ON. Kirim 0 dahulu.");
  } else if (command=='c') {
    portENTER_CRITICAL(&controlMux);
    bool busy=control.on;
    if (!busy) control.clearFault();
    portEXIT_CRITICAL(&controlMux);
    Serial.println(busy?"Kirim 0 dahulu.":"Fault dihapus; tetap OFF. Aktifkan a hanya setelah penyebab diperbaiki.");
  } else if (command=='r') {
    portENTER_CRITICAL(&controlMux);
    bool busy=control.on || control.automatic;
    if (!busy) {
      portENTER_CRITICAL(&flowMux);
      totalPulses=0;
      portEXIT_CRITICAL(&flowMux);
    }
    portEXIT_CRITICAL(&controlMux);
    if (busy) { Serial.println("Kirim 0 dahulu sebelum reset pulsa."); return; }
    previousPulses=0; flowHz=0; lastReportMs=millis();
    Serial.println("Total pulsa direset.");
  } else if (command=='w') { printWifiStatus(); }
  else if (command=='?' || command=='h') { printHelp(); showCalibration(); }
  else Serial.println("Perintah tidak dikenali. Kirim ? untuk bantuan.");
}
void handleSerial() {
  // Tidak menunggu newline secara blocking; timer tetap mengawasi pompa.
  for (uint8_t n=0;n<32 && Serial.available();++n) {
    char ch=Serial.read();
    if (ch=='\r' || ch=='\n') {
      if (serialOverflow) Serial.println("Perintah terlalu panjang; diabaikan.");
      else if (serialLength) {
        serialLine[serialLength]='\0'; executeCommand(serialLine); memset(serialLine,0,sizeof(serialLine));
      }
      serialLength=0; serialOverflow=false;
    } else if (!serialOverflow) {
      if (serialLength<sizeof(serialLine)-1) serialLine[serialLength++]=ch;
      else serialOverflow=true;
    }
  }
}
void measureDistance() {
  digitalWrite(TRIG_PIN,LOW); delayMicroseconds(2);
  digitalWrite(TRIG_PIN,HIGH); delayMicroseconds(10);
  digitalWrite(TRIG_PIN,LOW);
  echoUs=pulseIn(ECHO_PIN,HIGH,30000UL);
  const float cm=echoUs*0.0343f/2.0f;
  const bool valid=echoUs!=0 && validDistance(cm);
  const uint32_t now=millis();

  portENTER_CRITICAL(&controlMux);
  lastEchoValid=valid;
  if (distanceReady && !freshLocked(now)) {
    distanceReady=false;
    readingCount=0;
    readingIndex=0;
  }

  if (!valid) {
    if (missedEchoes<2) ++missedEchoes;
    // Satu gema hilang boleh memakai hasil yang masih segar ketika sedang mengisi.
    if (missedEchoes>=2 || !distanceReady) {
      distanceReady=false;
      filteredCm=NAN;
      readingCount=0;
      readingIndex=0;
    }
  } else {
    missedEchoes=0;
    readings[readingIndex]=cm;
    readingIndex=(readingIndex+1)%3;
    if (readingCount<3) ++readingCount;
    if (readingCount==3) {
      filteredCm=fmaxf(fminf(readings[0],readings[1]),fminf(fmaxf(readings[0],readings[1]),readings[2]));
      distanceReady=true;
      distanceStamp=now;
    }
  }
  portEXIT_CRITICAL(&controlMux);
}
bool lcdLine(uint8_t row,const char* message) {
  if (lcd.setCursor(0,row)!=0) return false;
  bool ended=false;
  for (uint8_t col=0;col<16;++col) {
    if (!ended && message[col]=='\0') ended=true;
    if (lcd.write(ended?' ':message[col])!=1) return false;
  }
  return true;
}
void updateLCD() {
  if (!lcdReady) return;
  uint32_t now=millis();
  portENTER_CRITICAL(&controlMux);
  PumpControl state=control;
  float cm=filteredCm, percent=levelLocked();
  bool fresh=freshLocked(now);
  portEXIT_CRITICAL(&controlMux);
  char row1[17],row2[32];
  if (fresh && std::isfinite(percent))
    snprintf(row1,sizeof(row1),"Air:%5.1f%% P:%s",percent,state.on?"ON":"OFF");
  else snprintf(row1,sizeof(row1),"Air:---%% P:%s",state.on?"ON":"OFF");
  if (state.fault!=Fault::NONE) {
    const char* messages[]={"","FAULT SENSOR","FAULT NO FLOW","FAULT FLOW LOST"};
    snprintf(row2,sizeof(row2),"%s",messages[static_cast<uint8_t>(state.fault)]);
  } else if (!fresh) snprintf(row2,sizeof(row2),"Jarak belum siap");
  else if (!validCalibration(emptyCm,fullCm)) snprintf(row2,sizeof(row2),"J:%5.1f Isi F",cm);
  else if ((now/3000)%2==0) snprintf(row2,sizeof(row2),"J:%5.1fcm %s",cm,state.automatic?"AUTO":"TES");
  else snprintf(row2,sizeof(row2),"F:%5.1fHz %s",flowHz,state.on?(state.flowConfirmed?"OK":"WAIT"):"OFF");
  if (!lcdLine(0,row1) || !lcdLine(1,row2)) {
    lcdReady=false;
    Serial.println("LCD terputus; sensor dan pengawas pompa tetap berjalan.");
  }
}
void reportState() {
  uint32_t now=millis();
  portENTER_CRITICAL(&controlMux);
  PumpControl state=control;
  float cm=filteredCm, percent=levelLocked();
  bool fresh=freshLocked(now);
  portEXIT_CRITICAL(&controlMux);
  if (state.on!=loggedOn || state.automatic!=loggedAuto || static_cast<uint8_t>(state.fault)!=loggedFault) {
    loggedOn=state.on; loggedAuto=state.automatic; loggedFault=static_cast<uint8_t>(state.fault);
    Serial.printf("PERINTAH POMPA %s | Mode %s | Fault %s\n",state.on?"ON":"OFF",
      state.automatic?"AUTO":"MANUAL",faultText(loggedFault));
  }
  uint32_t elapsed=now-lastReportMs;
  if (elapsed<1000) return;
  uint64_t count=readPulses(), delta=count-previousPulses;
  previousPulses=count; lastReportMs=now;
  flowHz=static_cast<double>(delta)*1000.0/elapsed;
  portENTER_CRITICAL(&dashboardMux);
  dashboardSample = {flowHz, count, now, true};
  portEXIT_CRITICAL(&dashboardMux);
  if (fresh) Serial.printf("Jarak: %.2f cm",cm);
  else Serial.print("Jarak: TIDAK VALID");
  Serial.printf(" | ECHO: %lu us | Sampel: %u/3",echoUs,readingCount);
  if (fresh && std::isfinite(percent)) Serial.printf(" | Level: %.1f%%",percent);
  else Serial.print(" | Level: BELUM SIAP");
  Serial.printf(" | Pompa: %s | %s | Pulsa: %llu | Hz: %.1f | Total: %llu | Aliran: %s | Fault: %s\n",
    state.on?"ON":"OFF",state.automatic?"AUTO":"MANUAL",
    static_cast<unsigned long long>(delta),flowHz,static_cast<unsigned long long>(count),
    state.on && state.flowConfirmed?"TERDETEKSI":"BELUM DIKONFIRMASI",faultText(static_cast<uint8_t>(state.fault)));
}
void setup() {
  gpio_set_level(static_cast<gpio_num_t>(PUMP_PIN),LOW);
  pinMode(PUMP_PIN,OUTPUT); digitalWrite(PUMP_PIN,LOW);
  pinMode(TRIG_PIN,OUTPUT); digitalWrite(TRIG_PIN,LOW);
  pinMode(ECHO_PIN,INPUT); pinMode(FLOW_PIN,INPUT);
  Serial.setRxBufferSize(1024); Serial.begin(115200); delay(1000);
  Serial.println("HYDROSAFE CLOUD v1 - POMPA OFF SAAT INISIALISASI");
  Serial.println("TRIG26 ECHO27 FLOW33 SDA21 SCL22 RELAY23 aktif HIGH");
  storageReady=prefs.begin("hs-percent-v2",false);
  if (storageReady && prefs.getBytesLength("tank")==sizeof(CalibrationRecord)) {
    CalibrationRecord record={};
    if (prefs.getBytes("tank",&record,sizeof(record))==sizeof(record) && record.magic==CAL_MAGIC) {
      emptyCm=validDistance(record.empty)?record.empty:NAN;
      fullCm=validDistance(record.full)?record.full:NAN;
    }
  }
  attachInterrupt(digitalPinToInterrupt(FLOW_PIN),onPulse,FALLING);
  esp_timer_create_args_t args={};
  args.callback=guardCallback; args.dispatch_method=ESP_TIMER_TASK; args.name="hs_guard";
  if (esp_timer_create(&args,&guardTimer)==ESP_OK)
    timerReady=esp_timer_start_periodic(guardTimer,100000ULL)==ESP_OK;
  if (!timerReady) Serial.println("Pengawas gagal. Perintah ON ditolak.");
  if (Wire.begin(SDA_PIN,SCL_PIN,100000)) {
    Wire.setTimeOut(20); lcdReady=lcd.begin(16,2)==0;
    if (lcdReady) { lcd.backlight(); lcdReady=lcdLine(0,"HydroSafe Mini") && lcdLine(1,"AWAL POMPA OFF"); }
  }
  Serial.println(lcdReady?"LCD siap.":"LCD belum siap; gunakan Serial Monitor.");
  while (Serial.available()) Serial.read();
  lastReportMs=millis(); previousPulses=readPulses();
  printHelp(); showCalibration();
  Serial.println("Kirim w untuk melihat status HTTPS.");
  bool configured=CloudLink::start();

  // Hanya mengaktifkan mode. Guard menunggu tiga sampel valid sebelum ON.
  portENTER_CRITICAL(&controlMux);
  bool bootArmed=configured && AUTO_ON_BOOT && control.enableAuto(
    timerReady && validCalibration(emptyCm,fullCm)
  );
  portEXIT_CRITICAL(&controlMux);
  Serial.println(bootArmed ?
    "AUTO BOOT AKTIF: menunggu tiga pembacaan jarak valid. Kirim 0 untuk STOP." :
    "AUTO BOOT NONAKTIF: periksa kalibrasi/timer; kirim a setelah siap."
  );

}
void loop() {
  handleSerial();
  uint32_t now=millis();
  if (now-lastSensorMs>=500) { lastSensorMs=now; measureDistance(); }
  reportState();

  now=millis();
  if (now-lastLcdMs>=500) { lastLcdMs=now; updateLCD(); }
  delay(1);
}

// AKHIR PROGRAM HYDROSAFE MINI
