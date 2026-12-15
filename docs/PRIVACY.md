# Privacy

**Short version:** your documents stay on your phone unless you choose to
send them somewhere.

| Data | Leaves the device? |
|---|---|
| Scans, PDFs, OCR text, library | No, unless you turn on backup or sync |
| Backup / sync | Yes, to the cloud account **you** connect, after you agree; optionally encrypted with your password |
| AI tools, server OCR, Office conversion | Only the pages you send, after a consent prompt, to the LoloScan API you configured |
| LoloScan Cloud account | Email address and auth data at Supabase; files under your own private prefix |
| Cloud passwords and tokens | Never; stored in the Android Keystore |
| CamScanner or other app passwords | Never requested |
| Analytics / ads / tracking SDKs | None included |

Withdraw consent any time in **Settings → Privacy & Security**: uploads stop
immediately; files already in your cloud are not deleted by LoloScan (delete
them in your cloud account if you want). *Disconnect all cloud accounts*
removes all tokens from the device.

Account deletion: **LoloScan Cloud → Delete account** removes your Supabase
account and every stored object under your prefix. Local documents stay.

Android system backup (`allowBackup`) is disabled so Google's device backup
does not copy your library without you choosing it.
