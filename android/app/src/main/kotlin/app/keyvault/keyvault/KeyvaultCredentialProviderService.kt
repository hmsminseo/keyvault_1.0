package app.keyvault.keyvault

import android.app.PendingIntent
import android.content.Intent
import android.os.CancellationSignal
import android.os.OutcomeReceiver
import androidx.annotation.RequiresApi
import androidx.credentials.exceptions.ClearCredentialException
import androidx.credentials.exceptions.CreateCredentialException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.provider.AuthenticationAction
import androidx.credentials.provider.BeginCreateCredentialRequest
import androidx.credentials.provider.BeginCreateCredentialResponse
import androidx.credentials.provider.BeginCreatePublicKeyCredentialRequest
import androidx.credentials.provider.BeginGetCredentialRequest
import androidx.credentials.provider.BeginGetCredentialResponse
import androidx.credentials.provider.BeginGetPublicKeyCredentialOption
import androidx.credentials.provider.CreateEntry
import androidx.credentials.provider.CredentialEntry
import androidx.credentials.provider.CredentialProviderService
import androidx.credentials.provider.ProviderClearCredentialStateRequest
import androidx.credentials.provider.PublicKeyCredentialEntry
import org.json.JSONObject

/**
 * Android 14+ Credential Manager provider. Begin responses never include a
 * private key. Create and assert happen in [PasskeyProviderActivity] after
 * the vault is unlocked.
 */
@RequiresApi(34)
class KeyvaultCredentialProviderService : CredentialProviderService() {
    override fun onBeginCreateCredentialRequest(
        request: BeginCreateCredentialRequest,
        cancellationSignal: CancellationSignal,
        callback: OutcomeReceiver<BeginCreateCredentialResponse, CreateCredentialException>,
    ) {
        if (request !is BeginCreatePublicKeyCredentialRequest) {
            callback.onResult(BeginCreateCredentialResponse.Builder().build())
            return
        }
        val pending = pendingIntent(1, "create", "")
        val entry = CreateEntry.Builder(getString(R.string.app_name), pending)
            .setDescription(createDescription(request.requestJson))
            .build()
        callback.onResult(
            BeginCreateCredentialResponse.Builder()
                .addCreateEntry(entry)
                .build(),
        )
    }

    override fun onBeginGetCredentialRequest(
        request: BeginGetCredentialRequest,
        cancellationSignal: CancellationSignal,
        callback: OutcomeReceiver<BeginGetCredentialResponse, GetCredentialException>,
    ) {
        val option = request.beginGetCredentialOptions
            .filterIsInstance<BeginGetPublicKeyCredentialOption>()
            .firstOrNull()
        if (option == null) {
            callback.onResult(BeginGetCredentialResponse.Builder().build())
            return
        }
        val builder = BeginGetCredentialResponse.Builder()
        if (!PasskeyBridge.unlocked) {
            val pending = pendingIntent(2, "get", "")
            builder.addAuthenticationAction(
                AuthenticationAction.Builder(getString(R.string.app_name), pending)
                    .build(),
            )
            callback.onResult(builder.build())
            return
        }
        val rpId = rpIdOf(option.requestJson)
        val allow = allowIds(option.requestJson)
        val entries = mutableListOf<CredentialEntry>()
        for (row in PasskeyBridge.summaries) {
            val cred = row["credentialId"] ?: continue
            val rowRp = row["rpId"] ?: continue
            if (rpId.isNotEmpty() && rowRp != rpId) {
                continue
            }
            if (allow.isNotEmpty() && cred !in allow) {
                continue
            }
            val pending = pendingIntent(cred.hashCode(), "get", cred)
            entries.add(
                PublicKeyCredentialEntry.Builder(
                    this,
                    row["userName"] ?: getString(R.string.app_name),
                    pending,
                    option,
                )
                    .setDisplayName(row["userDisplayName"] ?: row["userName"] ?: "")
                    .build(),
            )
        }
        for (entry in entries) {
            builder.addCredentialEntry(entry)
        }
        if (entries.isEmpty()) {
            val pending = pendingIntent(3, "get", "")
            builder.addAuthenticationAction(
                AuthenticationAction.Builder(getString(R.string.app_name), pending)
                    .build(),
            )
        }
        callback.onResult(builder.build())
    }

    override fun onClearCredentialStateRequest(
        request: ProviderClearCredentialStateRequest,
        cancellationSignal: CancellationSignal,
        callback: OutcomeReceiver<Void?, ClearCredentialException>,
    ) {
        callback.onResult(null)
    }

    private fun pendingIntent(code: Int, mode: String, credentialId: String): PendingIntent {
        val intent = Intent(this, PasskeyProviderActivity::class.java).apply {
            putExtra(PasskeyBridge.EXTRA_MODE, mode)
            putExtra(PasskeyBridge.EXTRA_CREDENTIAL_ID, credentialId)
        }
        val flags = PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        return PendingIntent.getActivity(this, code, intent, flags)
    }

    private fun createDescription(requestJson: String): String {
        return try {
            val json = JSONObject(requestJson)
            val publicKey = json.optJSONObject("publicKey") ?: json
            val rp = publicKey.optJSONObject("rp")
            val user = publicKey.optJSONObject("user")
            val rpName = rp?.optString("name").orEmpty().ifEmpty { rp?.optString("id").orEmpty() }
            val userName = user?.optString("name").orEmpty()
            listOf(rpName, userName).filter { it.isNotEmpty() }.joinToString(" · ")
        } catch (_: Exception) {
            getString(R.string.app_name)
        }
    }

    private fun rpIdOf(requestJson: String): String {
        return try {
            val json = JSONObject(requestJson)
            val publicKey = json.optJSONObject("publicKey") ?: json
            publicKey.optString("rpId").lowercase()
        } catch (_: Exception) {
            ""
        }
    }

    private fun allowIds(requestJson: String): Set<String> {
        return try {
            val json = JSONObject(requestJson)
            val publicKey = json.optJSONObject("publicKey") ?: json
            val list = publicKey.optJSONArray("allowCredentials") ?: return emptySet()
            buildSet {
                for (i in 0 until list.length()) {
                    val id = list.optJSONObject(i)?.optString("id").orEmpty()
                    if (id.isNotEmpty()) {
                        add(id)
                    }
                }
            }
        } catch (_: Exception) {
            emptySet()
        }
    }
}
