# Tidy Phone

Cross-platform (Flutter) phone cleaner. On-device only, no ads, no accounts.

| Feature | Android | iOS |
|---|---|---|
| Junk files (tmp, log, bak, thumbnails, leftover APKs, own cache) | yes (needs All files access) | own cache only |
| Large files | yes | large videos in photo library |
| Duplicate photos (perceptual hash) | yes | yes |
| Unused apps + uninstall | yes (needs Usage access) | not possible on iOS |
| Weekly scan reminder | yes | yes |
| Compress videos (keeps original until you delete it) | yes | yes |
| Swipe review: duplicates and screenshots | yes | yes |
| Duplicate contacts (merge numbers/emails into one) | yes | yes |

Safety rules: nothing is deleted without selecting it and confirming. Photo deletes also show the system prompt.
The suggested "keep" photo in each duplicate group is the highest resolution, then oldest.

## Run
    flutter pub get
    flutter test
    flutter run            # or: flutter build apk --release

## Before publishing
- Play Store: MANAGE_EXTERNAL_STORAGE needs a Permission Declaration Form; PACKAGE_USAGE_STATS and REQUEST_DELETE_PACKAGES also get reviewed. Consider dropping all-files access and using the Storage Access Framework if rejected.
- Set your own applicationId, app icon, and release signing key.
- iOS: photo usage text is already in Info.plist; edit wording if you like.
- Monetization: none yet. A single optional one-time "support the app" purchase fits the no-ads goal.
