package id.hydrosafe.hydrosafe_mini

import android.app.Activity
import android.content.Intent
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    private val preferences by lazy { getSharedPreferences("hydrosafe", MODE_PRIVATE) }
    private var export: Pair<String, MethodChannel.Result>? = null

    private fun key(): SecretKey {
        val alias = "hydrosafe_access_v1"
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance("AES", "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        return generator.generateKey()
    }

    private fun save(token: String) {
        if (token.isEmpty()) {
            preferences.edit().remove("access").apply()
            return
        }
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val blob = cipher.iv + cipher.doFinal(token.toByteArray())
        preferences.edit().putString("access", Base64.encodeToString(blob, Base64.NO_WRAP)).apply()
    }

    private fun loadToken(): String {
        val bytes = Base64.decode(preferences.getString("access", "") ?: "", Base64.NO_WRAP)
        if (bytes.isEmpty()) return ""
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))
        return String(cipher.doFinal(bytes, 12, bytes.size-12), Charsets.UTF_8)
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"hydrosafe/device").setMethodCallHandler { call, result ->
            try {
                when(call.method) {
                    "load" -> result.success(mapOf("token" to loadToken(), "prefs" to preferences.getString("prefs","")))
                    "token" -> { save(call.arguments as String); result.success(null) }
                    "prefs" -> { preferences.edit().putString("prefs",call.arguments as String).apply(); result.success(null) }
                    "csv" -> {
                        if(export!=null) { result.error("busy","Ekspor sedang berjalan",null); return@setMethodCallHandler }
                        val intent=Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type="text/csv"
                            putExtra(Intent.EXTRA_TITLE,call.argument<String>("name"))
                        }
                        export=Pair(call.argument<String>("data")!!,result)
                        startActivityForResult(intent,140)
                    }
                    else -> result.notImplemented()
                }
            } catch(e: Exception) {
                if(call.method=="csv") export=null
                result.error("device","Operasi perangkat gagal.",null)
            }
        }
    }

    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?) {
        super.onActivityResult(requestCode,resultCode,data)
        if(requestCode!=140) return
        val (text,result)=export?:return
        export=null
        val uri=data?.data
        if(resultCode!=Activity.RESULT_OK || uri==null){result.success(false);return}
        Thread {
            try {
                requireNotNull(contentResolver.openOutputStream(uri,"wt")).use { it.write(text.toByteArray()) }
                runOnUiThread { result.success(true) }
            } catch(e:Exception){runOnUiThread { result.error("csv","Gagal menulis CSV",null) }}
        }.start()
    }
}
