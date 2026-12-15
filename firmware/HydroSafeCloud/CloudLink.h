#pragma once
#include <esp_http_client.h>
#include <esp_crt_bundle.h>
#include <cJSON.h>
#include <time.h>

namespace CloudLink {
constexpr char ENDPOINT[] = "https://hydrosafe-mini-iot.stephen-rubi-7906.chatgpt.site/api/tank";
struct Config {
  char ssid[33];
  char password[65];
  char token[129];
};
static Config config{};
static volatile int statusCode = 0;
static volatile bool updating = false;

static bool valid(const Config &c) {
  if (c.ssid[32] || c.password[64] || c.token[128] || !c.ssid[0] || strlen(c.token)<32) return false;
  for (const char *p=c.token; *p; ++p)
    if (!(isalnum((unsigned char)*p) || strchr("-_.~+/=", *p))) return false;
  return true;
}

static bool setField(cJSON *root,const char *name,char *dst,size_t size) {
  const char *s=cJSON_GetStringValue(cJSON_GetObjectItemCaseSensitive(root,name));
  if (!s || strlen(s)>=size) return false;
  strcpy(dst,s);
  return true;
}

// Only the physical USB serial interface accepts credentials. Never echo them.
static void configure(const char *line) {
  Config next{};
  cJSON *root=cJSON_Parse(line);
  bool ok=root && setField(root,"ssid",next.ssid,sizeof(next.ssid))
    && setField(root,"password",next.password,sizeof(next.password))
    && setField(root,"token",next.token,sizeof(next.token)) && valid(next);
  cJSON_Delete(root);
  if (!ok || !storageReady) {
    Serial.println("HS_CONFIG_INVALID");
    return;
  }
  updating=true;
  stopAll();
  if (prefs.putBytes("cloud-v1",&next,sizeof(next))!=sizeof(next)) {
    updating=false;
    Serial.println("HS_CONFIG_ERROR");
    return;
  }
  Serial.println("HS_CONFIG_OK");
  Serial.flush();
  ESP.restart();
}

static bool apply(char action) {
  portENTER_CRITICAL(&controlMux);
  const uint32_t now=millis();
  float level=freshLocked(now) && lastEchoValid ? levelLocked() : NAN;
  bool accepted=false;
  if (action=='0') {
    control.stop();
    accepted=true;
  } else if (!updating && timerReady && std::isfinite(level)) {
    if (action=='1' && !control.automatic)
      accepted=control.manualTest(now,readPulses(),true,level);
    else if (action=='a' && !control.on)
      accepted=control.resumeAuto(now,readPulses(),level);
  }
  gpio_set_level(static_cast<gpio_num_t>(PUMP_PIN),control.on?HIGH:LOW);
  portEXIT_CRITICAL(&controlMux);
  return accepted;
}

struct Response {
  char data[256];
  size_t used;
  bool overflow;
};

static esp_err_t receive(esp_http_client_event_t *event) {
  if (event->event_id==HTTP_EVENT_ON_DATA && event->data_len>0) {
    Response &out=*static_cast<Response*>(event->user_data);
    if (out.used+event->data_len>=sizeof(out.data)) out.overflow=true;
    else {
      memcpy(out.data+out.used,event->data,event->data_len);
      out.used+=event->data_len;
      out.data[out.used]=0;
    }
  }
  return ESP_OK;
}

static int process(Response &response,uint32_t elapsed,bool &changed) {
  if (response.overflow) return -2;
  cJSON *root=cJSON_ParseWithLengthOpts(response.data,response.used+1,nullptr,true);
  const auto *action=cJSON_GetObjectItemCaseSensitive(root,"action");
  const auto *remaining=cJSON_GetObjectItemCaseSensitive(root,"remaining");
  const char *code=cJSON_GetStringValue(action);
  bool ok=cJSON_IsNumber(remaining) && (cJSON_IsNull(action) ||
    (code && strlen(code)==1 && strchr("01a",code[0])));
  if (ok && code && remaining->valuedouble>elapsed && remaining->valuedouble<=5000 && !updating) {
    changed=apply(code[0]);
    Serial.println(changed?"HS_COMMAND_OK":"HS_COMMAND_REJECTED");
  }
  cJSON_Delete(root);
  return ok?200:-2;
}

// All DNS, NTP and TLS work is outside loop() and the pump timer.
static void worker(void*) {
  Response out{};
  esp_http_client_config_t opts{};
  opts.url=ENDPOINT;
  opts.method=HTTP_METHOD_POST;
  opts.crt_bundle_attach=esp_crt_bundle_attach;
  opts.disable_auto_redirect=true;
  opts.timeout_ms=6000;
  opts.event_handler=receive;
  opts.user_data=&out;
  opts.buffer_size=2048;
  opts.keep_alive_enable=true;
  auto client=esp_http_client_init(&opts);
  if (!client) { Serial.println("HS_INIT_ERROR"); vTaskDelete(nullptr); return; }
  char auth[140];
  snprintf(auth,sizeof(auth),"Bearer %s",config.token);
  esp_http_client_set_header(client,"OAI-Sites-Authorization",auth);
  esp_http_client_set_header(client,"X-HydroSafe","mini");
  esp_http_client_set_header(client,"Content-Type","application/json");
  esp_http_client_set_header(client,"Accept-Encoding","identity");
  uint32_t retry=2000, lastWifi=millis(), lastTimeSync=0;
  bool clockStarted=false;
  int previous=-99;
  for (;;) {
    vTaskDelay(pdMS_TO_TICKS(250));
    if (updating) continue;
    if (WiFi.status()!=WL_CONNECTED) {
      if (millis()-lastWifi>15000) { WiFi.reconnect(); lastWifi=millis(); }
      statusCode=0;
      previous=-99;
      continue;
    }
    if (!clockStarted || (time(nullptr)<1735689600 && millis()-lastTimeSync>60000)) {
      configTime(0,0,"time.cloudflare.com","time.google.com","pool.ntp.org");
      lastTimeSync=millis();
      clockStarted=true;
      Serial.println("HS_WIFI_OK | sinkronisasi waktu");
    }
    if (time(nullptr)<1735689600) continue;
    char json[320];
    int len=makeTelemetry(json,sizeof(json));
    if (len<=0) continue;
    out={};
    esp_http_client_set_post_field(client,json,len);
    const uint32_t started=millis();
    const auto err=esp_http_client_perform(client);
    int result=err==ESP_OK?esp_http_client_get_status_code(client):-1;
    bool changed=false;
    if (result==200) result=process(out,millis()-started,changed);
    statusCode=result;
    if (result!=previous) {
      Serial.printf("HS_HTTP %d | %s\n",result,esp_err_to_name(err));
      previous=result;
    }
    if (result!=200) {
      esp_http_client_close(client);
      vTaskDelay(pdMS_TO_TICKS(retry));
      retry=retry>=30000?60000:retry*2;
    } else {
      retry=2000;
      if (!changed) vTaskDelay(pdMS_TO_TICKS(1750));
    }
  }
}

static bool start() {
  if (!storageReady || prefs.getBytesLength("cloud-v1")!=sizeof(config) ||
      prefs.getBytes("cloud-v1",&config,sizeof(config))!=sizeof(config) || !valid(config)) {
    Serial.println("HS_NEEDS_SETUP");
    return false;
  }
  WiFi.persistent(false);
  WiFi.setHostname("hydrosafe-mini");
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.begin(config.ssid,config.password);
  if (xTaskCreate(worker,"hs_https",12288,nullptr,1,nullptr)!=pdPASS)
    Serial.println("HS_TASK_ERROR");
  return true;
}
}
