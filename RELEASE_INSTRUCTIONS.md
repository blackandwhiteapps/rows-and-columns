# Release Instructions for Google Play

## Step 1: Create a Keystore

If you don't already have a keystore, create one by running:

```bash
cd android
keytool -genkey -v -keystore keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

You'll be prompted to:
- Enter a password for the keystore (save this securely!)
- Enter a password for the key (can be the same or different)
- Enter your name, organization, city, state, and country code

**IMPORTANT**: Keep the keystore file and passwords secure. You'll need them for all future updates.

## Step 2: Configure key.properties

Edit `android/key.properties` and replace:
- `YOUR_KEYSTORE_PASSWORD` with your keystore password
- `YOUR_KEY_PASSWORD` with your key password

The file should look like:
```
storePassword=your_actual_keystore_password
keyPassword=your_actual_key_password
keyAlias=upload
storeFile=../keystore.jks
```

## Step 3: Build the App Bundle

Run the following command to build the release app bundle:

```bash
flutter build appbundle --release
```

The app bundle will be created at:
`build/app/outputs/bundle/release/app-release.aab`

## Step 4: Upload to Google Play

1. Go to [Google Play Console](https://play.google.com/console)
2. Create a new app or select your existing app
3. Go to "Production" → "Create new release"
4. Upload the `app-release.aab` file
5. Fill in the release notes
6. Review and publish

## Notes

- The `keystore.jks` file and `key.properties` are already in `.gitignore` to keep them secure
- Never commit your keystore or passwords to version control
- Keep backups of your keystore in a secure location
- You'll need the same keystore for all future updates to your app



