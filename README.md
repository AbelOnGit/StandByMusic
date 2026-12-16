<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:191414,100:1DB954&height=230&section=header&text=StandBy%20Music&fontSize=64&fontColor=ffffff&animation=fadeIn&fontAlignY=36&desc=A%20StandBy-style%20music%20screen%20for%20your%20iPhone&descSize=18&descAlignY=58" alt="StandBy Music banner" />

<a href="https://github.com/AbelOnGit/StandByMusic/releases/latest">
  <img src="https://readme-typing-svg.demolab.com?font=Fira+Code&weight=500&size=22&duration=3000&pause=1000&color=1DB954&center=true&vCenter=true&width=700&lines=Now+playing+from+Spotify+or+Apple+Music;Swipe+to+a+customizable+clock;Real+volume+slider+and+output+picker;Built+for+the+nightstand" alt="Animated tagline" />
</a>

<br/>

![iOS](https://img.shields.io/badge/iOS-17%2B-000000?style=for-the-badge&logo=apple&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-5-F05138?style=for-the-badge&logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-0A84FF?style=for-the-badge&logo=swift&logoColor=white)
![Spotify](https://img.shields.io/badge/Spotify-1DB954?style=for-the-badge&logo=spotify&logoColor=white)
![Apple Music](https://img.shields.io/badge/Apple%20Music-FA243C?style=for-the-badge&logo=applemusic&logoColor=white)
![Sideload](https://img.shields.io/badge/Install-Sideload-8E8E93?style=for-the-badge)

<!-- Add these once the repo is public and has a release (shields.io cannot read private repos):
![Release](https://img.shields.io/github/v/release/AbelOnGit/StandByMusic?style=for-the-badge&color=1DB954)
![Stars](https://img.shields.io/github/stars/AbelOnGit/StandByMusic?style=for-the-badge&color=1DB954)
![Downloads](https://img.shields.io/github/downloads/AbelOnGit/StandByMusic/total?style=for-the-badge&color=1DB954)
-->

<br/>

**[Download](https://github.com/AbelOnGit/StandByMusic/releases/latest)**
&nbsp;&bull;&nbsp;
**[Install](#install)**
&nbsp;&bull;&nbsp;
**[Spotify setup](#spotify-setup)**
&nbsp;&bull;&nbsp;
**[Features](#features)**

</div>

---

## About

StandBy Music puts what you are listening to on a full-screen, landscape display that looks and feels like the music screen in iOS StandBy. Leave your iPhone on a charger on the desk or the nightstand and it shows the album art, the song, the progress, and the controls. Swipe over and it becomes a clock you can customize.

**Version 1.0**

It works with **Spotify** (log in once) and **Apple Music**. iOS does not let normal apps see what other apps are playing, so for Spotify the app logs in and asks Spotify directly what you are listening to.

> This is a lookalike app made by a fan. It is not the real StandBy and is not made by Apple or Spotify.

---

## Screenshots

<!-- Add your own screenshots to an assets/ folder with these names, or change the paths. -->

<div align="center">
<table>
  <tr>
    <td align="center"><img src="assets/music.png" width="420" alt="Music screen" /><br/><sub>Music screen</sub></td>
    <td align="center"><img src="assets/clock.png" width="420" alt="Clock screen" /><br/><sub>Clock screen</sub></td>
  </tr>
</table>
</div>

---

## Features

<table>
  <tr>
    <td width="50%" valign="top">

### Now playing
- StandBy-style landscape layout with big album art
- Background colors taken from the album art
- Title and artist scroll when they are too long
- Play, pause, previous, next, and a seekable progress bar
- Remembers the last track, so it never opens blank

    </td>
    <td width="50%" valign="top">

### Sources
- **Spotify:** one-tap login with the real Spotify sign-in page
- **Apple Music:** reads what the Music app is playing
- Switches to whichever one is playing
- Stays logged in between launches

    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">

### Controls
- Volume icon expands into a working slider
- Hardware volume buttons move the slider
- Audio output button opens the iOS device list (speaker, Bluetooth, AirPlay)
- The screen stays awake while it is open

    </td>
    <td width="50%" valign="top">

### Clock mode
- Swipe between the music, clock, and About pages
- Digital, Analog, World, and Float clock styles
- Long-press the clock to open the editor and customize it with a live preview
- Adjust Font, Weight, Width, Size, 24-hour time, Seconds, Date, clock color, background, and night mode
- Remembers the last page you were on

    </td>
  </tr>
</table>

---

## Clock customization

Long-press the clock page to open the editor. It works like the iOS Lock Screen editor: swipe between clock styles, tap to change the options, and see your changes live.

| Option | What you can change |
| --- | --- |
| **Style** | Digital, Analog, World, or Float |
| **Font** | System, Rounded, Serif, or Mono |
| **Weight** | Adjust the clock font weight with the Weight slider |
| **Width** | Adjust the clock font width with the Width slider |
| **Size** | Adjust the clock size with the Size slider |
| **24-hour** | Toggle 12-hour or 24-hour time |
| **Seconds** | Show or hide seconds |
| **Date** | Show or hide the date |
| **Color** | Choose a preset clock color or use the Custom color picker |
| **Background** | Choose Album colors, Black, Solid, or Gradient |
| **Background color** | Choose a color when Solid or Gradient is selected |
| **Night mode** | Toggle night dimming and red tint; set the start hour (the effect runs until 7:00 AM) |

---

## Install

StandBy Music is not on the App Store. You install it by sideloading the `.ipa` file.

1. Download the latest `.ipa` from the **[Releases page](https://github.com/AbelOnGit/StandByMusic/releases/latest)**.
2. Open it with a sideloading tool such as **[AltStore](https://altstore.io)** or **[Sideloadly](https://sideloadly.io)**, and sign in with your Apple ID.
3. On your iPhone, turn on **Developer Mode** (Settings, Privacy & Security) if it asks.
4. Open **Settings, General, VPN & Device Management** and trust your developer profile.
5. Open StandBy Music.

> Apps signed with a free Apple ID expire after **7 days** and need to be re-signed. AltStore can refresh them for you automatically.

---

## Spotify setup

To show what you are playing on Spotify, the app needs a **Client ID** from a free Spotify developer app. It takes about two minutes, and nothing is shared with anyone else.

<details>
<summary><b>How do I get a Spotify Client ID?</b></summary>

<br/>

1. Go to **[developer.spotify.com/dashboard](https://developer.spotify.com/dashboard)** and log in with your Spotify account.
2. Click **Create app**.
3. Give it any name and description, such as "StandBy Music".
4. Under **Redirect URI**, enter exactly the line below and click **Add**:
   ```
   standbymusic://callback
   ```
5. If it asks which API you plan to use, choose **Web API**. Agree to the terms and click **Save**.
6. Open the app. Your **Client ID** is on the overview page. Copy it. You do **not** need the Client Secret, so never paste it anywhere.
7. The app owner can sign in automatically. To let other accounts use the app, open **User Management** and add up to five other users using their full name and Spotify account email exactly.
8. Open StandBy Music, paste the Client ID, and tap **Log in with Spotify**.

**Spotify Personal tier:** for personal, non-commercial use. The app owner and up to five other Spotify users added in User Management can use it. The app owner needs Spotify Premium, and playback controls require Premium for the signed-in user. You can create up to 25 apps per developer account; Personal-tier apps share account-level quotas and are subject to rate limits. Check [Spotify's access tier documentation](https://developer.spotify.com/personal/documentation/web-api/concepts/access-tiers) for current details.

</details>

<details>
<summary><b>Troubleshooting</b></summary>

<br/>

- **The Spotify login fails or shows an error:** check that the redirect address is exactly `standbymusic://callback`, and that your Spotify account is listed under User Management.
- **Nothing shows up:** start playing a song in Spotify or Apple Music first. Long-press the album art to open the debug sheet and see what the app is reading.
- **The app stops opening after a week:** free Apple ID signing expired. Sign it again with your sideloading tool.
- **Controls do nothing in Spotify:** open the Spotify app and start playing on this phone, so Spotify has an active device.

</details>

---

## Built with

<div align="center">

![Swift](https://img.shields.io/badge/Swift-F05138?style=flat-square&logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-0A84FF?style=flat-square&logo=swift&logoColor=white)
![Xcode](https://img.shields.io/badge/Xcode-147EFB?style=flat-square&logo=xcode&logoColor=white)
![GitHub Actions](https://img.shields.io/badge/GitHub%20Actions-2088FF?style=flat-square&logo=githubactions&logoColor=white)
![Spotify Web API](https://img.shields.io/badge/Spotify%20Web%20API-1DB954?style=flat-square&logo=spotify&logoColor=white)

</div>

Pure Apple frameworks, no third-party packages. Spotify login uses the standard PKCE flow, so there is no client secret anywhere. Builds run on GitHub Actions.

---

## Disclaimer

StandBy Music is an independent project. It is **not affiliated with, endorsed by, or sponsored by Apple or Spotify**. "StandBy," "iPhone," and "Apple Music" are trademarks of Apple Inc. "Spotify" is a trademark of Spotify AB.

<!-- Add a LICENSE file and a License section here when you decide which license to use. -->

<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:191414,100:1DB954&height=120&section=footer" alt="" />

</div>
