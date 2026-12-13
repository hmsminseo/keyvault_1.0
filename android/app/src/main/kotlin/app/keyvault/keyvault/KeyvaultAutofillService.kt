package app.keyvault.keyvault

import android.annotation.TargetApi
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.CancellationSignal
import android.service.autofill.AutofillService
import android.service.autofill.Dataset
import android.service.autofill.FillCallback
import android.service.autofill.FillRequest
import android.service.autofill.FillResponse
import android.service.autofill.InlinePresentation
import android.service.autofill.SaveCallback
import android.service.autofill.SaveInfo
import android.service.autofill.SaveRequest
import android.view.autofill.AutofillValue
import android.widget.RemoteViews
import androidx.autofill.inline.v1.InlineSuggestionUi

/**
 * Android autofill. The response built here never contains a vault secret.
 * Field values are [AutofillPolicy.placeholder]. The real username and
 * password are added only by [AutofillActivity] after unlock.
 */
class KeyvaultAutofillService : AutofillService() {
    override fun onFillRequest(
        request: FillRequest,
        cancellationSignal: CancellationSignal,
        callback: FillCallback,
    ) {
        val parsed = AutofillParser.fromFill(packageManager, request)
        if (parsed == null || parsed.fieldIds().isEmpty()) {
            callback.onSuccess(null)
            return
        }
        AutofillBridge.fill = AutofillBridge.Fill(
            usernameId = parsed.usernameId,
            passwordId = parsed.passwordId,
            packageName = parsed.packageName,
            certSha256 = parsed.certSha256,
            webDomain = parsed.webDomain,
        )
        val pending = PendingIntent.getActivity(
            this,
            1,
            Intent(this, AutofillActivity::class.java).apply {
                putExtra(AutofillBridge.EXTRA_MODE, "fill")
            },
            pendingFlags(),
        )
        val presentation = RemoteViews(packageName, android.R.layout.simple_list_item_1).apply {
            setTextViewText(android.R.id.text1, AutofillPolicy.presentation)
        }
        val placeholder = AutofillValue.forText(AutofillPolicy.placeholder())
        val dataset = Dataset.Builder().apply {
            setAuthentication(pending.intentSender)
            for (id in parsed.fieldIds()) {
                setValue(id, placeholder, presentation)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                inlinePresentation(request, pending)?.let { setInlinePresentation(it) }
            }
        }.build()
        val response = FillResponse.Builder()
            .addDataset(dataset)
            .setSaveInfo(
                SaveInfo.Builder(
                    SaveInfo.SAVE_DATA_TYPE_PASSWORD or SaveInfo.SAVE_DATA_TYPE_USERNAME,
                    parsed.fieldIds(),
                ).build(),
            )
            .build()
        callback.onSuccess(response)
    }

    override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
        val parsed = AutofillParser.fromSave(packageManager, request)
        if (parsed == null || parsed.password.isEmpty()) {
            callback.onFailure("Nothing to save")
            return
        }
        AutofillBridge.replaceSave(
            AutofillBridge.Save(
                packageName = parsed.packageName,
                certSha256 = parsed.certSha256,
                webDomain = parsed.webDomain,
                title = parsed.title,
                username = parsed.username,
                password = parsed.password,
                callback = callback,
            ),
        )
        parsed.password = ""
        try {
            startActivity(
                Intent(this, AutofillActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS
                    putExtra(AutofillBridge.EXTRA_MODE, "save")
                },
            )
        } catch (_: Exception) {
            AutofillBridge.cancel()
        }
    }

    private fun pendingFlags(): Int {
        val mutability = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }
        return mutability or PendingIntent.FLAG_CANCEL_CURRENT
    }

    @TargetApi(Build.VERSION_CODES.R)
    private fun inlinePresentation(
        request: FillRequest,
        pending: PendingIntent,
    ): InlinePresentation? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return null
        }
        val specs = request.inlineSuggestionsRequest?.inlinePresentationSpecs
        val spec = specs?.firstOrNull() ?: return null
        val slice = InlineSuggestionUi.newContentBuilder(pending)
            .setTitle(AutofillPolicy.presentation)
            .build()
            .slice
        return InlinePresentation(slice, spec, false)
    }
}
