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
 * Field values are [AutofillPolicy.placeholder]. The real values are added
 * only by [AutofillActivity] after unlock.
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
        val cardsOn = AutofillPrefs.flag(this, "autofill_cards", true)
        val identityOn = AutofillPrefs.flag(this, "autofill_identity", true)
        val totpOn = AutofillPrefs.flag(this, "autofill_fill_totp", true)
        val fields = parsed.fields.filter { field ->
            when {
                field.kind.isCard() -> cardsOn
                field.kind.isIdentity() && field.kind != FieldKind.Email -> identityOn
                field.kind == FieldKind.Otp -> totpOn
                else -> true
            }
        }
        if (fields.isEmpty()) {
            callback.onSuccess(null)
            return
        }
        val kind = when {
            parsed.hasLogin() -> "login"
            parsed.hasCard() && cardsOn -> "card"
            parsed.hasIdentity() && identityOn -> "identity"
            else -> "login"
        }
        AutofillBridge.fill = AutofillBridge.Fill(
            usernameId = parsed.usernameId,
            passwordId = parsed.passwordId,
            packageName = parsed.packageName,
            certSha256 = parsed.certSha256,
            webDomain = parsed.webDomain,
            fields = fields,
            kind = kind,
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
            for (field in fields) {
                setValue(field.id, placeholder, presentation)
            }
            val inlineOn = AutofillPrefs.flag(this@KeyvaultAutofillService, "autofill_inline", true)
            if (inlineOn && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                inlinePresentation(request, pending)?.let { setInlinePresentation(it) }
            }
        }.build()
        val saveOn = AutofillPrefs.flag(this, "autofill_save", true)
        val response = FillResponse.Builder().addDataset(dataset)
        if (saveOn) {
            var saveTypes = 0
            if (parsed.hasLogin()) {
                saveTypes = saveTypes or SaveInfo.SAVE_DATA_TYPE_PASSWORD or
                    SaveInfo.SAVE_DATA_TYPE_USERNAME
            }
            if (parsed.hasCard() && cardsOn) {
                saveTypes = saveTypes or SaveInfo.SAVE_DATA_TYPE_CREDIT_CARD
            }
            if (parsed.hasIdentity() && identityOn) {
                saveTypes = saveTypes or SaveInfo.SAVE_DATA_TYPE_ADDRESS
            }
            if (saveTypes == 0) {
                saveTypes = SaveInfo.SAVE_DATA_TYPE_GENERIC
            }
            val required = saveRequiredIds(parsed, fields)
            if (required.isNotEmpty()) {
                response.setSaveInfo(
                    SaveInfo.Builder(saveTypes, required).build(),
                )
            }
        }
        callback.onSuccess(response.build())
    }

    override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
        if (!AutofillPrefs.flag(this, "autofill_save", true)) {
            callback.onFailure("Save is off")
            return
        }
        val parsed = AutofillParser.fromSave(packageManager, request)
        if (parsed == null) {
            callback.onFailure("Nothing to save")
            return
        }
        val kind = parsed.saveKind()
        val expiry = parsed.valueOf(FieldKind.CardExpiry).ifEmpty {
            val month = parsed.valueOf(FieldKind.CardExpiryMonth)
            val year = parsed.valueOf(FieldKind.CardExpiryYear)
            if (month.isEmpty() && year.isEmpty()) "" else "$month/$year"
        }
        val address = listOf(
            parsed.valueOf(FieldKind.PostalAddress),
            parsed.valueOf(FieldKind.PostalCode),
        ).filter { it.isNotEmpty() }.joinToString(", ")
        val name = parsed.valueOf(FieldKind.PersonName).ifEmpty {
            listOf(
                parsed.valueOf(FieldKind.GivenName),
                parsed.valueOf(FieldKind.FamilyName),
            ).filter { it.isNotEmpty() }.joinToString(" ")
        }
        if (kind == "login" && parsed.password.isEmpty()) {
            callback.onFailure("Nothing to save")
            parsed.wipe()
            return
        }
        if (kind == "card" && parsed.valueOf(FieldKind.CardNumber).isEmpty()) {
            callback.onFailure("Nothing to save")
            parsed.wipe()
            return
        }
        if (kind == "identity" &&
            name.isEmpty() &&
            parsed.valueOf(FieldKind.Email).isEmpty() &&
            parsed.username.isEmpty() &&
            parsed.valueOf(FieldKind.Phone).isEmpty() &&
            address.isEmpty()
        ) {
            callback.onFailure("Nothing to save")
            parsed.wipe()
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
                kind = kind,
                holder = parsed.valueOf(FieldKind.CardHolder),
                number = parsed.valueOf(FieldKind.CardNumber),
                expiry = expiry,
                cvv = parsed.valueOf(FieldKind.CardCvv),
                name = name,
                email = parsed.valueOf(FieldKind.Email).ifEmpty { parsed.username },
                phone = parsed.valueOf(FieldKind.Phone),
                address = address,
                callback = callback,
            ),
        )
        parsed.wipe()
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

    private fun saveRequiredIds(
        parsed: ParsedAutofill,
        fields: List<ParsedField>,
    ): Array<android.view.autofill.AutofillId> {
        val required = mutableListOf<android.view.autofill.AutofillId>()
        when (parsed.saveKind()) {
            "card" -> fields.filter { it.kind == FieldKind.CardNumber }.forEach { required.add(it.id) }
            "identity" -> fields.firstOrNull { it.kind.isIdentity() }?.let { required.add(it.id) }
            else -> {
                parsed.passwordId?.let { required.add(it) }
                if (required.isEmpty()) {
                    parsed.usernameId?.let { required.add(it) }
                }
            }
        }
        if (required.isEmpty()) {
            required.addAll(fields.map { it.id }.distinct())
        }
        return required.toTypedArray()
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
