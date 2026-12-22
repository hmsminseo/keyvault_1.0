package app.keyvault.keyvault

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/** Receives the OAuth redirect and hands the URI back to [MainActivity]. */
class OAuthCallbackActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val callback = intent?.data?.toString().orEmpty()
        val launch = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            putExtra(EXTRA_CALLBACK, callback)
        }
        startActivity(launch)
        finish()
    }

    companion object {
        const val EXTRA_CALLBACK = "oauth_callback"
    }
}
