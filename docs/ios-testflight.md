# Getting Daybook onto your iPhone with TestFlight

**None of this has been run.** The workflow `.github/workflows/ios-testflight.yml` needs your Apple account, which nobody else has, so it has only been read and checked for syntax. The first real run may need a fix or two. If it stops, the log says which step failed; send it to the lead.

The app and the widget each carry a privacy manifest (`ios/Runner/PrivacyInfo.xcprivacy` and `ios/WeightWidget/PrivacyInfo.xcprivacy`). Apple may still refuse an upload or email about it. The known case is a disk space call inside device_info_plus, a library the health plugin uses: the app throws the number away, and none of Apple's allowed reasons is true of that, so it is not declared. SQLite, the barcode library and one helper library also ship as their own frameworks with no manifest, and Apple may name those too. See the common errors.

The Daybook repository is public: anything committed, and every workflow log, can be read by anyone. Never commit these files or paste their contents anywhere.

Have these ready before the first run:
- Accept every agreement waiting in App Store Connect first.
- Create the app record in App Store Connect before the first run.
- Make both profiles only AFTER both App IDs have the App Group set up (and HealthKit on the app).
- Save the secrets with no trailing spaces.
- Whatever colour a run ends, look in TestFlight before starting another run.

You need: a Windows PC, a browser, your iPhone, a credit card for Apple ($99 a year) and the GitHub repository open in your browser. You do not need a Mac.

Keep every file you make below out of the Daybook folder and out of git. Paste them only into GitHub's secret boxes (step 8), never into chat, email, an issue or a document.

## What goes where (the ids this project uses)

| Thing | Exact value |
|---|---|
| App bundle id | `io.github.bartbasi.daybook` |
| Widget bundle id | `io.github.bartbasi.daybook.WeightWidget` |
| App Group | `group.io.github.bartbasi.daybook` |
| Capabilities on the app | App Groups, HealthKit |
| Capabilities on the widget | App Groups |

## Step 1. Join the Apple Developer Program

1. Go to https://developer.apple.com/programs/enroll/ and tap Start Your Enrollment.
2. Sign in with the Apple ID you want to own the account (two-factor sign in must be on).
3. Choose Individual (just you) unless you want the account in Play, Inc.'s name. A company enrollment needs a D-U-N-S number and takes longer.
4. Pay the $99 fee. Approval can take from minutes to a couple of days. You can go on once https://developer.apple.com/account shows Certificates, Identifiers and Profiles.

## Step 2. Find your Team ID

1. Go to https://developer.apple.com/account and open Membership details.
2. Copy the Team ID (ten letters and digits). You need it in step 8.

## Step 3. Create the App Group and the two App IDs

All of this is at https://developer.apple.com/account/resources/identifiers/list.

1. Click the blue plus. Choose App Groups, Continue. Description: `Daybook`. Identifier: `group.io.github.bartbasi.daybook`. Continue, Register.
2. Click the plus again. Choose App IDs, Continue, then App, Continue.
   - Description: `Daybook`
   - Bundle ID: choose Explicit and type `io.github.bartbasi.daybook`
   - Under Capabilities tick App Groups and HealthKit. Do not tick anything under HealthKit's Clinical Health Records.
   - Click Continue, Register.
3. Open the new `Daybook` App ID in the list. Next to App Groups click Configure, tick `group.io.github.bartbasi.daybook`, Continue, Save (and Confirm if asked).
4. Click the plus again. App IDs, App. Description: `Daybook Weight Widget`. Explicit Bundle ID: `io.github.bartbasi.daybook.WeightWidget`. Tick App Groups only. Continue, Register.
5. Open `Daybook Weight Widget`, click Configure next to App Groups, tick the same group, Continue, Save.

## Step 4. Make a private key and a certificate request on Windows

Apple normally has a Mac do this. Git for Windows includes OpenSSL, so Git Bash does it instead.

1. Open the Start menu, type `Git Bash`, press Enter.
2. Make a private folder in your user folder (not in the Daybook folder) and go into it. Type each line and press Enter:

```
mkdir -p ~/daybook-signing
cd ~/daybook-signing
openssl genrsa -out distribution.key 2048
MSYS_NO_PATHCONV=1 openssl req -new -key distribution.key -out distribution.csr -subj "/emailAddress=YOUR-EMAIL/CN=Daybook Distribution/C=US"
```

Replace `YOUR-EMAIL` with your Apple ID email. `~/daybook-signing` is `C:\Users\<your name>\daybook-signing`.

`distribution.key` is the private key. Apple never sees it and cannot give it back. If you lose it you have to make a new certificate (step 5 again, and step 6 again).

Where to keep it safe: copy the whole `daybook-signing` folder into your password manager as attachments, or onto an encrypted drive or USB stick you keep. Do not put it in the Daybook folder, in a cloud folder that is shared, or in email.

## Step 5. Create the distribution certificate and make the .p12

1. Go to https://developer.apple.com/account/resources/certificates/list and click the plus.
2. Under Software choose Apple Distribution, Continue.
3. Click Choose File, pick `distribution.csr` from the `daybook-signing` folder, Continue.
4. Click Download. Move `distribution.cer` into the `daybook-signing` folder.
5. Back in Git Bash (still in that folder):

```
openssl x509 -inform DER -in distribution.cer -out distribution.pem
openssl pkcs12 -export -inkey distribution.key -in distribution.pem -out distribution.p12 -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1
```

6. If, after the line above, no password prompt appears and nothing happens, press Ctrl+C and run the same line again starting with winpty and a space.
7. It asks for an export password, twice. Make up a long one and put it in your password manager. This is the secret `IOS_DISTRIBUTION_CERT_PASSWORD` in step 8. (The odd options in the command make a file that the Mac in GitHub's runner can read. A plain command often makes one it rejects as having a wrong password.)

Apple allows only a few distribution certificates per account. If the page says you have too many, revoke one you no longer use.

## Step 6. Create the two App Store provisioning profiles

At https://developer.apple.com/account/resources/profiles/list click the plus.

1. Under Distribution choose App Store Connect, Continue.
2. App ID: choose `Daybook (io.github.bartbasi.daybook)`. Continue.
3. Certificate: tick the Apple Distribution certificate you made in step 5. Continue.
4. Provisioning Profile Name: `Daybook App Store`. Generate, then Download. Move the file to the `daybook-signing` folder.
5. Repeat with App ID `Daybook Weight Widget (io.github.bartbasi.daybook.WeightWidget)`, the same certificate, and the name `Daybook Widget App Store`.

If you later change an App ID's capabilities, open its profile, Edit, Save, and download it again. A profile made before the change does not have the new capability.

## Step 7. Create the app in App Store Connect and an API key

The app record:

1. Go to https://appstoreconnect.apple.com. If a banner says an agreement needs accepting, open Business (or Agreements) and accept it. Uploads fail until you do.
2. Open Apps, click the plus, New App.
3. Platform iOS. Name: `Daybook` (it must be unused on the App Store; if Apple says it is taken, use another name now, it can be changed later). Primary language: English (U.S.). Bundle ID: choose `Daybook - io.github.bartbasi.daybook`. SKU: `daybook`. User Access: Full Access. Create.

The API key (only the Account Holder, or an Admin the Account Holder allows, can make one):

1. Open Users and Access, then Integrations, then App Store Connect API, Team Keys. The first time, click Request Access.
2. Click the plus (Generate API Key). Name: `Daybook CI`. Access: Developer. That is the smallest role Apple lists for uploading builds. If an upload still says "not authorized", make a new key with App Manager.
3. Click Generate. Click Download API Key next to it. **Apple lets you download the `.p8` only once.** Move `AuthKey_XXXXXXXXXX.p8` into the `daybook-signing` folder.
4. Write down two values from the same page: the Key ID (ten characters, also in the file name) and the Issuer ID (a long id with dashes, shown at the top of the page).

## Step 8. Put everything into GitHub secrets

First make the base64 text for the three files. In PowerShell (Start menu, type `PowerShell`). Each command copies the text to the clipboard; paste it into the secret box right away, then run the next one:

```
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\daybook-signing\distribution.p12")) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\daybook-signing\APP-PROFILE-FILE.mobileprovision")) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\daybook-signing\WIDGET-PROFILE-FILE.mobileprovision")) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\daybook-signing\AuthKey_XXXXXXXXXX.p8")) | Set-Clipboard
```

Replace `APP-PROFILE-FILE`, `WIDGET-PROFILE-FILE` and `XXXXXXXXXX` with the real file names (look in the folder; Apple names the profile files after the profile). The text comes out as one long line with no breaks, which is what the workflow expects. When you are done, copy something harmless so the clipboard no longer holds a secret.

Then in the GitHub repository open Settings, Secrets and variables, Actions, and click New repository secret for each of these eight. The name must match exactly.

| Secret name | What goes in it |
|---|---|
| `IOS_DISTRIBUTION_CERT_P12_BASE64` | Base64 of `distribution.p12` |
| `IOS_DISTRIBUTION_CERT_PASSWORD` | The export password from step 5 |
| `IOS_APP_PROFILE_BASE64` | Base64 of the app's `.mobileprovision` (`Daybook App Store`) |
| `IOS_WIDGET_PROFILE_BASE64` | Base64 of the widget's `.mobileprovision` (`Daybook Widget App Store`) |
| `APPLE_TEAM_ID` | The Team ID from step 2 |
| `APP_STORE_CONNECT_KEY_ID` | The API Key ID from step 7 |
| `APP_STORE_CONNECT_ISSUER_ID` | The Issuer ID from step 7 |
| `APP_STORE_CONNECT_KEY_P8_BASE64` | Base64 of `AuthKey_XXXXXXXXXX.p8` |

GitHub never shows a secret again after you save it, so keep the originals in `daybook-signing`.

## Step 9. Run the workflow

1. In the repository open the Actions tab.
2. In the list on the left click iOS TestFlight, then Run workflow, pick the branch (main), Run workflow.
3. Wait about 15 to 30 minutes. If a secret is missing, the first step stops at once with one sentence naming the missing ones.
4. A green run means the build was signed, checked and handed to Apple. The workflow checks that the widget is inside the app and that the signed app carries the App Group and HealthKit.

Every run gets a build number equal to the run's number, so each upload is accepted as new. Start a new run with Run workflow (not Re-run, which keeps the same number). Do not rename this workflow file: the count would start again at 1 and Apple would refuse the builds until the version in pubspec.yaml goes up. The version shown is still the one in `pubspec.yaml` (1.0.0). The workflow never changes the repository.

## Step 10. Install it from TestFlight

1. In App Store Connect open Apps, Daybook, TestFlight. The build shows as Processing for a few minutes to half an hour, and Apple emails you when it is done.
2. **Export compliance.** The build shows "Missing Compliance". Click Manage next to it and answer Apple's questions. Daybook's `Info.plist` does not contain `ITSAppUsesNonExemptEncryption`, so Apple asks every time. The answer is yours to give. The facts: Daybook's only network connection is HTTPS to Open Food Facts for barcode lookups. That HTTPS uses standard TLS from the library built into Flutter (BoringSSL) inside the app, not iOS's own networking. Daybook has no encryption of its own design and does not encrypt stored data or exports. Which answer fits is yours to decide. If you want the question never to appear again, ask the lead to add the `ITSAppUsesNonExemptEncryption` key with your answer; it was left out on purpose.
3. **Internal testers.** Under Internal Testing click the plus beside Internal Testing to make a group (for example `Me`), then add yourself as a tester. You must already be a user on the account (Users and Access); you are, as the account holder. Add the build to the group. Internal testers need no Apple review.
4. **On the iPhone.** Install the TestFlight app from the App Store, sign in with the same Apple ID, open it, and tap Install on Daybook. Open Daybook once, then add the widget (touch and hold the Home Screen, tap the plus, find Daybook).

## If something goes wrong

| What you see | Cause | Fix |
|---|---|---|
| First step: "These repository secrets are not set: ..." | A secret is missing or its name is misspelled | Add it in step 8 with the exact name |
| "The certificate file would not import" | Wrong password, or the base64 secret is cut off | Check `IOS_DISTRIBUTION_CERT_PASSWORD`; redo the base64 with the PowerShell command in step 8; if it still fails, redo the `pkcs12` command in step 5 exactly |
| "holds no Apple Distribution certificate with its private key" | The .p12 was made from a different key than the certificate's request | Make the .p12 again from the `distribution.key` that made the `.csr` you uploaded |
| "profile is for a different bundle id or team" | The wrong profile is in a secret (app and widget swapped), or `APPLE_TEAM_ID` is wrong | Check the two profile secrets and the Team ID |
| "profile does not include the App Group" or "does not include HealthKit" | The capability was added to the App ID after the profile was made, or never added | Fix the App ID (step 3), then Edit, Save and download the profile again (step 6), then redo its base64 secret |
| "development or ad hoc profile" | A Development profile was chosen | Make an App Store Connect profile (step 6) |
| Build fails with "No profile for team ... matching ..." or "doesn't match the signing certificate" | Certificate and profile come from different accounts or from different certificates | Make the profiles from the certificate in step 5, in the same Apple Developer account that owns the Team ID |
| Build fails with "requires a provisioning profile" for the widget | The widget's profile is missing or has another bundle id | Check `IOS_WIDGET_PROFILE_BASE64` |
| Upload says "Authentication failed", "not authorized" or 401 | Wrong Key ID or Issuer ID, key revoked, or too small a role | Check the two ids; if they are right, make a new key with the App Manager role (step 7) |
| Upload says the bundle id was not found | No app record for it | Create the app in App Store Connect (step 7) |
| Upload says an agreement must be accepted | The Program License Agreement is waiting | Accept it in App Store Connect, Business |
| Upload says "bundle version must be higher" | Build number already used | Start a new run with Run workflow (not Re-run, which keeps the same number) |
| Apple emails ITMS-91053, or the build never leaves Processing | Code in the app, the widget or a library uses an API Apple wants declared, and the manifests do not name it | The two manifests exist already. Send the email to the lead; it names the API category (for example NSPrivacyAccessedAPICategoryDiskSpace) and the file it came from. Do not add a reason code that is not true of how the app uses the API |
| The widget shows only its name on the phone | The App Group is missing from one of the two profiles | See the App Group row above |

Both the app and the widget must be signed with the same certificate and carry the same App Group, or the widget cannot read what the app saves.
