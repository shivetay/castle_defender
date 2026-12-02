package com.shivetay.dunhold.google

import android.os.CancellationSignal
import android.util.Log
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.GetCredentialProviderConfigurationException
import androidx.credentials.exceptions.GetCredentialUnsupportedException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.Executor

/**
 * Wtyczka Android v2 „DunholdGoogle” (#292, ADR 0032).
 *
 * - [sign_in] pokazuje systemowy wybór konta Google (Credential Manager, „Sign in with Google”)
 *   i oddaje grze token ID sygnałem `sign_in_succeeded`. Token od razu idzie z gry do Supabase Auth;
 *   wtyczka go nie zapisuje i nie loguje.
 * - `nonce` to skrót SHA-256 nonce z gry: Google wpisuje go do tokenu, a Supabase sprawdza go
 *   z surowym nonce, więc token z innego logowania nie przejdzie.
 * - Błąd idzie sygnałem `sign_in_failed` jako `kod|szczegół`. Kod (GoogleAuth.PLUGIN_ERRORS w grze) to
 *   `canceled`, `no_credential`, `network`, `unavailable` albo `error`. Szczegół to typ wyjątku
 *   Credential Manager i numer statusu Usług Google Play z treści wyjątku (np. `TYPE_USER_CANCELED 16`),
 *   bo „anulowanie” zgłaszają też błędy konfiguracji klienta OAuth. Samej treści wyjątków nie
 *   przekazujemy ani nie logujemy (może mieć dane konta).
 */
class DunholdGoogle(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "DunholdGoogle"
        /** Numer statusu Usług Google Play w treści wyjątku, np. „[16] Account reauth failed.”. */
        private val STATUS = Regex("\\[(\\d{1,6})]")
    }

    private var busy = false

    override fun getPluginName(): String = "DunholdGoogle"

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("sign_in_succeeded", String::class.java),
        SignalInfo("sign_in_failed", String::class.java),
    )

    /** Logowanie kontem Google; `serverClientId` to identyfikator klienta OAuth typu Web. */
    @UsedByGodot
    fun sign_in(serverClientId: String, nonce: String) {
        val act = activity
        if (act == null || serverClientId.isEmpty()) {
            emitSignal("sign_in_failed", "unavailable")
            return
        }
        if (busy) {
            return
        }
        busy = true
        val option = GetSignInWithGoogleOption.Builder(serverClientId)
            .setNonce(nonce)
            .build()
        val request = GetCredentialRequest.Builder()
            .addCredentialOption(option)
            .build()
        act.runOnUiThread {
            CredentialManager.create(act).getCredentialAsync(
                act,
                request,
                CancellationSignal(),
                // odpowiedź na wątku UI, bez androidx.core (przy compileOnly nie ma zależności przechodnich)
                Executor { act.runOnUiThread(it) },
                object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                    override fun onResult(result: GetCredentialResponse) {
                        busy = false
                        val credential = result.credential
                        if (credential is CustomCredential &&
                            credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                        ) {
                            val token = try {
                                GoogleIdTokenCredential.createFrom(credential.data).idToken
                            } catch (e: Exception) {
                                ""
                            }
                            if (token.isNotEmpty()) {
                                emitSignal("sign_in_succeeded", token)
                                return
                            }
                        }
                        Log.w(TAG, "sign_in_failed: unexpected credential")
                        emitSignal("sign_in_failed", "error|unexpected_credential")
                    }

                    override fun onError(e: GetCredentialException) {
                        busy = false
                        val detail = errorDetail(e)
                        Log.w(TAG, "sign_in_failed: $detail")
                        emitSignal("sign_in_failed", errorCode(e) + "|" + detail)
                    }
                },
            )
        }
    }

    private fun errorCode(e: GetCredentialException): String = when (e) {
        is GetCredentialCancellationException -> "canceled"
        is NoCredentialException -> "no_credential"
        is GetCredentialProviderConfigurationException, is GetCredentialUnsupportedException -> "unavailable"
        else -> if (e.type.contains("NETWORK", ignoreCase = true)) "network" else "error"
    }

    /** Typ wyjątku (ostatni człon `e.type`) i numer statusu `[N]` z treści; tylko litery, cyfry i `_`. */
    private fun errorDetail(e: GetCredentialException): String {
        val type = e.type.substringAfterLast('.').filter { it.isLetterOrDigit() || it == '_' }.take(48)
        val status = STATUS.find(e.errorMessage?.toString() ?: "")?.groupValues?.get(1) ?: ""
        return if (status.isEmpty()) type else "$type $status"
    }
}
