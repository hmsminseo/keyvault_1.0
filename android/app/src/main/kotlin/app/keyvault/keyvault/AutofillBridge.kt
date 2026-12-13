package app.keyvault.keyvault

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.service.autofill.SaveCallback
import android.view.autofill.AutofillId
import android.view.autofill.AutofillManager

/**
 * In-memory handoff between the autofill service and the unlock activity.
 * Passwords stay in this process. They are not put in intent extras, and
 * [toString] does not include them.
 */
internal object AutofillBridge {
    const val EXTRA_MODE = "keyvault_autofill_mode"
    const val CHANNEL = "app.keyvault/autofill"

    class Fill(
        val usernameId: AutofillId?,
        val passwordId: AutofillId?,
        val packageName: String,
        val certSha256: String,
        val webDomain: String,
    ) {
        override fun toString(): String = "Fill"
    }

    class Save(
        val packageName: String,
        val certSha256: String,
        val webDomain: String,
        val title: String,
        val username: String,
        var password: String,
        val callback: SaveCallback,
    ) {
        fun wipe() {
            password = ""
        }

        override fun toString(): String = "Save"
    }

    @Volatile
    var fill: Fill? = null

    @Volatile
    var save: Save? = null

    fun replaceSave(next: Save) {
        val previous = save
        previous?.wipe()
        previous?.callback?.onFailure("Replaced")
        save = next
    }

    fun completeSave() {
        val current = save
        save = null
        current?.wipe()
        current?.callback?.onSuccess()
    }

    fun cancel() {
        val current = save
        save = null
        fill = null
        current?.wipe()
        current?.callback?.onFailure("Cancelled")
    }
}

internal object AutofillStatus {
    fun enabled(context: Context): Boolean {
        val manager = context.getSystemService(AutofillManager::class.java) ?: return false
        return manager.hasEnabledAutofillServices()
    }

    fun enableIntent(context: Context): Intent {
        return Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE).apply {
            data = Uri.parse("package:${context.packageName}")
        }
    }

    fun open(activity: Activity) {
        activity.startActivity(enableIntent(activity))
    }
}
