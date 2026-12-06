# GC-33 Final — 01: Android store identity and upload signing

Candidate against develop `8b4ad212dda61e4ec789f6527eb30e68817e0677`. This is an incremental prerequisite, not GC-33 Final acceptance. All provider routes, catalog values, database migrations, existing art and iOS settings remain unchanged.

## Build contract

- Normal development/CI builds (unset or `SAIL_STORE_BUILD=false`) retain the existing application ID, namespace and local release signing. They must NOT be uploaded to Play Console.
- `SAIL_STORE_BUILD=true` reads the already ignored `apps/mobile/android/key.properties`. A missing or invalid identity, upload key path, alias or credential fails configuration; no debug signing fallback occurs. The Android namespace and Auth callback scheme are unchanged. Only use this mode for an intended store release build, not routine development.
- The file must remain local and must never be shared, pasted into chat, committed or included in artifacts. Keep the upload keystore and its passwords backed up independently outside the repository. Do not use the default Android debug key. Filename/alias checks reject common debug defaults but do not prove the certificate is an approved upload certificate.
- Example property names (illustrative only, choose actual values locally after approval):

```properties
applicationId=io.sailandsolve
storeFile=C:/private/sail-signing/upload.jks
storePassword=REPLACE_LOCALLY
keyAlias=upload
keyPassword=REPLACE_LOCALLY
```

`io.sailandsolve` is only a proposed identity, not verified available or registered. Confirm the final package ID before the first Play upload. Use forward slashes in Windows Java properties paths, or escaped backslashes. Passwords are Java properties values; escape special characters as appropriate. Restrict file access to the build operator. The patch does not create a keystore or change existing signing secrets.

## Local verification

From the repository root in PowerShell, with a clean base and the existing Flutter toolchain:

```powershell
Remove-Item Env:SAIL_STORE_BUILD -ErrorAction SilentlyContinue
Push-Location apps/mobile
flutter build apk --debug --no-pub
Pop-Location
```

With no private `android/key.properties` present, `SAIL_STORE_BUILD=true` must fail configuration (use `gradlew.bat :app:signingReport` in `apps/mobile/android` to check; do not delete or overwrite a real properties file). Clear the environment flag afterwards. After an actual upload key and identity have been provisioned, build the intended AAB with `flutter build appbundle --release --no-pub` in store mode and independently verify the final package and signer against the approved Play upload certificate. The AAB is not approved for upload until other release, privacy, native provider and content gates are satisfied.

## Remaining work

- Approve the permanent Android and iOS identifiers; provision the accounts, signing keys and test track. Android SDK, billing policy, target requirements and actual AAB signing still need validation on the local toolchain.
- Separate the production catalog/policy from development fixtures; do not activate development SKUs/rewards for real money. The existing verified ledger/receipt and GC-39 stop-new-admissions semantics must be preserved.
- Configure genuine Google Play Developer API, license testing, authenticated RTDN and reconciliation; test AdMob consent/SSV through a real HTTPS ingress preserving the signed raw query. No provider activation is included in this prerequisite.
- Implement Apple verification using Apple's maintained server library after reviewing the separate verifier runtime decision; test native association, notifications, refunds and Sandbox. Do not trust decoded JWS data without certificate/signature validation.
- Hosted production, device tests, legal/tax/refund/retention approval, actual store configuration, and credential/backup operations remain external gates. Do not mark GC-33 Final PASS based on a build or this patch alone.

Validation for the candidate: exact original Gradle blob checked against GitHub; apply/whitespace checks in a sparse reconstructed repository. No Android Gradle or Flutter runtime validation is claimed by the patch author. No dependency, provider, payment or remote state changes.
