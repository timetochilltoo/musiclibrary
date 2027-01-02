# Music Library — Project Handoff

Last updated: 2 January 2027
Repository: `https://github.com/timetochilltoo/musiclibrary.git`
Primary branch: `main`

## Current resume — album artist in iPad Now Playing

The iPad companion uses the published album artist in system Now
Playing. Album detail, playback bar navigation, and auto-advance all
pass the same album credit to playback. A blank or missing credit
leaves the artist fields empty when the track changes.

The 15 focused tests, 327 Debug tests, 316 Release tests, Swift build,
iPad Simulator builds, and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-system-artist-{focused,debug,release,build,project-ios,ios}.log`.
The disposable simulator verified both MediaPlayer artist fields,
retention on pause and seek, and clearing when an uncredited track
starts or playback stops. Physical iPad presentation remains unverified.

Next review **track and disc numbers in iPad Now Playing**. Use the
published track and disc numbers and omit unavailable values. The
latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — album artwork in iPad Now Playing

System Now Playing displays the active album’s verified cached cover.
Pause and seek preserve it. Track changes and Stop clear the old image,
and verified snapshot refreshes reevaluate the active album’s cover.
The MediaPlayer bridge cancels superseded loads and only applies
artwork to the audio session and player that requested it.

The 18 focused tests, 326 Debug tests, 315 Release tests, Swift build,
iPad Simulator builds, and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-system-artwork-{focused,debug,release,build,project-ios,ios}.log`.
The disposable simulator verified the first cover, resizing, persistence
on pause, replacement, stale request rejection, refresh in the same
audio session, corrupt-cover handling, and clearing on Stop. Lock
Screen and Control Center presentation remain unverified on hardware.

Next review **album artist in iPad Now Playing**. Use the album artist
already published in the read-only snapshot when available. The latest
packaged Mac app is Music Library 0.72 build 73 with SQLite schema 17.
See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — system Play/Pause in iPad Now Playing

The iPad companion accepts a system Play/Pause toggle for the active
audio session. It saves the playhead when pausing and resumes the same
track at that position. The command is disabled when playback clears.
A queued command for a retired session is ignored.

The 14 focused tests, 326 Debug tests, 315 Release tests, Swift build,
iPad Simulator builds, and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-system-toggle-{focused,debug,release,build,project-ios,ios}.log`.
The disposable simulator invoked the toggle path programmatically and
verified saved position, resume in the same session, Now Playing rates,
and command enablement. Physical media controls remain unverified.

Next review **album artwork in iPad system Now Playing**. Reuse the
companion’s existing verified cover cache and guard asynchronous
results against a changed audio session. The latest packaged Mac app
is Music Library 0.72 build 73 with SQLite schema 17. See the
[migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — system Stop in iPad Now Playing

The iPad companion accepts system Stop during active or paused playback.
It saves the playhead through the same path as the in-app Stop button,
clears Now Playing, and withdraws the Stop command. A delayed command
for a retired audio session is ignored.

The 14 focused tests, 326 Debug tests, 315 Release tests, Swift build,
iPad Simulator builds, and whitespace checks passed. The first Release
run hit the existing MusicBrainz rate-limit timing assertion. The
standalone rerun passed. Logs are at
`/private/tmp/musiclibrary-pad-system-stop-{focused,debug,release-retry,build,project-ios,ios}.log`.
The disposable simulator invoked the Stop path programmatically and
verified command enablement, saved position, and cleared Now Playing.
Physical iPad media controls remain unverified.

Next review **system Play/Pause toggle in iPad Now Playing**. Route it
through the existing pause-and-save and resume flows. The latest packaged
Mac app is Music Library 0.72 build 73 with SQLite schema 17. See the
[migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — Previous and Next in iPad Now Playing

System Previous and Next select the nearest mapped track in the current
disc. They use the in-app replacement flow to save the outgoing position
and restore the incoming track’s saved position. Commands are disabled
at the corresponding disc boundary and while another track opens. The
handler and player both check the original audio session ID.

The 13 focused tests, 325 Debug tests, 314 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-system-step-{focused,debug,release,build,ios}.log`.
The disposable simulator checked both command states at the disc
boundaries, skipped a physical-only track, saved and restored positions,
and verified both commands disabled on Stop. It invoked the command path
programmatically. Physical iPad media controls remain unverified.

Next review **a system Stop command for iPad Now Playing**. Save the
current playhead using the existing Stop path. The latest packaged Mac
app is Music Library 0.72 build 73 with SQLite schema 17. See the
[migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — seeking from iPad Now Playing

The companion accepts system position changes for the active seekable
track. It uses the same seek flow as the in-app scrubber, updates Now
Playing, and saves the new position. Seeking to zero clears the saved
entry. Each handler is tied to the audio session that registered it,
so a delayed command cannot seek a replacement track.

The 12 focused tests, 324 Debug tests, 313 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-system-seek-{focused,debug,release,build,ios}.log`.
The disposable simulator verified command enablement, a saved and
published seek while paused, clearing at zero, and disabling on Stop.
The fixture invoked the shared system seek path programmatically. The
Control Center gesture remains unverified on a physical iPad.

Next review **Previous and Next commands in iPad system media controls**.
Reuse the mapped-track selection and current-disc boundaries. The latest
packaged Mac app is Music Library 0.72 build 73 with SQLite schema 17.
See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — iPad audio output disconnects

The companion observes audio route changes alongside audio-session
interruptions. When an output disconnects, it pauses the current track,
saves the position, and updates Now Playing. Device connections and
route overrides leave playback in its current state. Playback resumes
on explicit request after reconnecting.

The 12 focused tests, 324 Debug tests, 313 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-route-loss-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator posted connection, override and disconnect
notifications during silent playback. The disconnect saved the position
and set the Now Playing rate to zero. Reconnecting kept the track paused
until explicit Resume. Physical audio hardware remains unverified.

Next review **seeking from iPad system media controls**. Route the
system timeline command through the active player’s existing seek flow.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — iPad audio interruptions

The companion handles system audio deactivation on iPadOS 27 and the
interruption-began notification on older versions. It pauses the active
track, saves the last usable position, and publishes a paused Now Playing
rate. An interruption cancels an open in progress and invalidates a
pending automatic advance. Resume is explicit and restores the sampled
playhead if the interruption reset the audio player’s time.

The 12 focused tests, 324 Debug tests, 313 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-interruption-{focused,debug,release,build,ios}.log`.
The disposable iPad simulator posted an iPadOS 27 session-deactivation
notification during silent audio. It verified rate zero and a saved
resume position, then stayed paused until explicit Resume. Physical
interruptions and delivery on older iPadOS versions remain unverified.

Next review **pausing the iPad player when headphones or a wireless
audio route disconnects**. Use the same playhead and Now Playing handling.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — iPad Now Playing metadata

The companion reports track title, album, duration, elapsed time and
playback rate to the iPad Now Playing display. Start, pause, resume and
seek publish a new anchor time. Stop and playback end clear the entry.
Apple’s Now Playing eligibility requires a remote command handler. System
Play and Pause drive the existing player, and Pause saves a local resume
position. The companion uses its existing foreground audio session.

The 11 focused tests, 323 Debug tests, 312 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-system-metadata-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator read the published MediaPlayer fields
while playing silent audio, verified the paused rate and saved position,
and verified Stop cleared the entry. The fixture invoked the system pause
handler programmatically. Control Center rendering and hardware buttons
remain unverified on a physical iPad.

Next review **keeping iPad Now Playing and local resume data in sync
during audio session interruptions**. Start with the shared playback
controller. The latest packaged Mac app is Music Library 0.72 build 73
with SQLite schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — saved time beside Resume

Inactive tracks in iPad album detail show the device-local saved time
below Resume. The timestamp uses minutes and seconds, or includes hours
for longer positions. VoiceOver receives the time as the button’s value.
The active track continues to show live time in the playback bar.

The 10 focused tests, 322 Debug tests, 311 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-resume-time-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator showed 0:09 and 1:02:03 under Resume and
plain Play on an unsaved track. VoiceOver and physical iPad interaction
remain unverified.

Next review **publishing the current track and playback position to
iPad system media controls**. Use the shared playback session and keep
the first slice focused on metadata. The latest packaged Mac app is Music
Library 0.72 build 73 with SQLite schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — Start Over for a track

In iPad album detail, tracks with a saved position have a playback
options menu next to the primary action. Start Over opens the selected
track from 0:00 through the Play Disc restart flow. It clears the saved
position after playback starts successfully. A failed or cancelled open
keeps the saved position. The menu is disabled when audio is unavailable
or another open is in progress.

The 10 focused tests, 322 Debug tests, 311 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-start-over-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator invoked Start Over programmatically. The
failed open kept the saved 0:09. A successful open began at 0:00 and
cleared the saved position. Physical touch input and SMB playback remain
unverified.

Next review **showing the saved timestamp beside Resume** in album detail.
Keep the time secondary to the track title and use the existing local
position. The latest packaged Mac app is Music Library 0.72 build 73 with
SQLite schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — resume labels in album detail

Inactive tracks with a positive, finite device-local position show
Resume in iPad album detail. Tracks without a saved position show Play.
The existing audio loader checks the saved position against the selected
file’s duration, and the active row reflects whether playback is paused.

The 10 focused tests, 322 Debug tests, 311 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-resume-{focused,debug,release,build,ios}.log`.
The disposable simulator showed Resume beside a seeded track and Play
beside a fresh track. Programmatic activation restored 0:09 in the
playback bar. Physical touch input and SMB playback remain unverified.

Next review **a Start Over action for an individual track with a saved
position**. Use the same successful-start behavior as Play Disc. The
latest packaged Mac app is Music Library 0.72 build 73 with SQLite schema
17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — adaptive playback bar layout

At compact width or accessibility text sizes, the iPad playback bar
puts track information above the four transport buttons. Accessibility
sizes give the track and album titles extra lines and the space normally
occupied by the cover thumbnail. The controls retain 44-point targets
and the timeline spans the available width.
At regular width with standard text sizes, the metadata and transport
share a row.

The 10 focused tests, 322 Debug tests, 311 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-adaptive-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator showed all four transport controls and
the scrubber at regular width, 320-point compact width, and 320-point
compact width with the largest Dynamic Type setting. Long titles can
still truncate at that combination. The fixture simulated playback.
Physical iPad multitasking and SMB playback remain unverified.

Next review **showing Resume on inactive tracks with a saved position**
in iPad album detail. Reuse the existing local resume flow. The latest
packaged Mac app is Music Library 0.72 build 73 with SQLite schema 17.
See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — Stop in the playback bar

The iPad playback bar has a square Stop button alongside the other
transport controls. It saves the current track position for both playing
and paused tracks. At the beginning it clears the prior saved position.
Stop releases the playing session, cancels any pending replacement open,
and dismisses the bar when playback and opening have ended.

The 10 focused tests, 322 Debug tests, 311 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-pad-stop-{focused,debug,release,build,ios}.log`.

The disposable iPad Simulator invoked Stop programmatically while a
synthetic track was paused at 0:09. The bar disappeared and the stored
position updated from 0:05 to 0:09. Physical touch input and SMB playback
remain unverified.

Next review **the iPad playback bar at compact widths and larger text
sizes**. Keep the active title and transport controls readable and easy
to reach. The latest packaged Mac app is Music Library 0.72 build 73 with
SQLite schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — disc context in the playback bar

The iPad playback bar shows `Disc N · Album` for multidisc editions.
The number comes from the published disc containing the active track,
and the prefix stays visible when a long album title is shortened.
Single-disc editions and tracks without a current disc match show the
album subtitle alone. The existing disc lookup also serves Previous and
Next.

The 9 focused tests, 321 Debug tests, 310 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-disc-context-{focused,debug,release,build,ios}.log`.
The disposable simulator showed `Disc 2 · Violet Sessions` for a
paused track on disc two and `Acoustic Sessions` for a single-disc
edition, using synthetic audio. Physical iPad and SMB playback remain unverified.

Next review **a Stop action in the iPad playback bar**. Save the current
position locally before stopping and keep the transport compact. The
latest packaged Mac app is Music Library 0.72 build 73 with SQLite schema
17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — open the playing album at its active track

The iPad playback bar opens the playing edition with the active track
centered, including on a later disc. The shortcut captures the track ID
at the time of navigation. If it is absent from the edition, the detail
opens at the top. Entries from the Albums grid and list open at the top.

The 9 focused tests, 321 Debug tests, 310 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-open-active-track-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator opened the ordinary route at the top. Its
programmatically invoked playback-bar shortcut bypassed a search with
no matches and centered track 46 on disc two, still paused at 0:09.
Physical touch input and SMB playback remain unverified.

Next review **showing disc context in the playback bar for multidisc
editions**. Use the published disc identity and keep the metadata compact.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — jump to the active track

The iPad album-detail toolbar shows a target icon when the album
contains the playing or paused track. Jump to Active Track centers the
row using its stable track ID, including on a later disc. The action
changes the scroll position and respects Reduce Motion.

The 9 focused tests, 321 Debug tests, 310 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-track-jump-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator invoked the toolbar action programmatically
and centered track 46 on disc two while it stayed paused at 0:09.
Physical touch input and SMB audio remain unverified.

Next review **opening the playing album at its active track from the
playback bar**. Reuse the detail view’s track IDs and scroll target. The
latest packaged Mac app is Music Library 0.72 build 73 with SQLite schema
17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — active track in album detail

The active iPad track row has a tinted background, an emphasized title,
and a Playing or Paused label. Its action reads Pause or Resume and
controls the active player. The marker follows the shared track ID when
playback advances. If the active track’s folder goes offline, the row
also shows its availability status.

The 9 focused tests, 321 Debug tests, 310 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-active-row-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator showed Playing with Pause on one track
and Paused with Resume on another, using synthetic audio. Physical touch
input and SMB audio remain unverified.

Next review **a jump to the active track in album detail** for long
track lists. Use the existing stable track ID. The latest packaged Mac
app is Music Library 0.72 build 73 with SQLite schema 17. See the
[migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — Play Disc in album detail

Each disc in iPad album detail has a Play Disc action. It selects the
first track with mapped audio, starts from zero, and clears its saved
resume position after the new playback starts. Each button is disabled
while audio is opening or when its disc has no mapped tracks. Play Disc
uses the same asset resolution and open flow as individual track play.

The 9 focused tests, 321 Debug tests, 310 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-play-disc-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator invoked Play Disc programmatically. It
skipped a physical-only first track, started the next track at 0:00,
cleared its saved position, and recorded one start. Physical touch input
and SMB audio remain unverified.

Next review **indicating the active track in iPad album detail** so
listeners can follow disc playback and distinguish playing from paused.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — automatic disc playback

The iPad companion advances after a successful track finish. It follows
the current snapshot’s disc order, skips tracks without mapped audio, and
stops at the disc boundary. Each automatic track starts from the beginning.
Successful completion clears the finished track’s saved resume position.
An outstanding manual open takes priority, and a stop or newer open
invalidates the pending continuation.

The 8 focused tests, 320 Debug tests, 309 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-disc-auto-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator played synthetic silent audio, skipped a
physical-only track, started the final mapped track from zero, and stopped
at disc one. The fixture cleared both finished-track resume positions and
recorded one automatic start. Physical iPad and SMB playback remain unverified.

Next review **a Play Disc action in album detail**. Start from the first
mapped track on the selected disc and reuse the current open flow. The
latest packaged Mac app is Music Library 0.72 build 73 with SQLite schema
17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — previous and next track controls

The iPad playback bar has Previous and Next controls for the playing
disc. They follow the published track order and skip tracks without
mapped audio. Each control is disabled at its disc boundary or while
another track opens. The replacement uses the same playback controller
as the track list, restoring the incoming resume position and saving the
outgoing one when the new track starts.

The 7 focused tests, 319 Debug tests, 308 Release tests, Swift build,
iPad Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-disc-step-{focused,debug,release,build,ios}.log`.

A disposable iPad Simulator fixture invoked Next programmatically. It
skipped a physical-only track, played the final mapped track on disc one,
saved 12 seconds for the outgoing track, and recorded the replacement
play. Screenshots show the disabled direction at each disc boundary.
Physical touch input and SMB playback remain unverified.

Next review **advancing to the next mapped track when playback finishes
successfully**. Use the current disc order and the existing audio-open
flow. The latest packaged Mac app is Music Library 0.72 build 73 with
SQLite schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — playback bar scrubber

The iPad playback bar has a native timeline slider with elapsed time and
duration. Dragging previews the selected time and release seeks on the
active audio session. A drag from an old session cannot change a
replacement track, even if the track ID matches. Seeking preserves the
play or pause state and saves the new position locally. Moving to the
beginning clears the previous saved position. Very short audio keeps its
time labels. Seeks at the end stop just before EOF to preserve pause.

The 6 focused tests, 318 Debug tests, 307 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-player-scrub-{focused,debug,release,build,ios}.log`.
The final iOS build log ends in `-final-ios.log`. A disposable simulator
fixture drove the slider’s binding and edit callbacks with a silent
track. It displayed 3:26 of 6:12 while paused and saved 206 seconds on
release. Physical touch input and SMB audio remain unverified.

Next review **previous and next track controls for the playing disc**.
Reuse the existing audio opening and resume flow. The latest packaged
Mac app is Music Library 0.72 build 73 with SQLite schema 17. See the
[migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — playback bar clock

The iPad playback bar shows elapsed time and duration below the playing
track and edition. It uses the active audio player's duration and the
existing one-second sampler, including the restored playhead when a
track resumes. Pause holds the display. Playback replacement and stop
clear the previous sample. Only the time label receives clock updates.

The 5 focused tests, 317 Debug tests, 306 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. The playback tests
cover ticking, stable pause, resuming at a saved position and stopping.
Logs are at `/private/tmp/musiclibrary-player-time-{focused,debug,release,build,ios}.log`.

On a disposable iPad Simulator, a synthetic silent track advanced from
1:18 to 1:22 with a fixed 6:12 duration. A separate launch paused at the
restored position of 1:12. Physical iPad and mapped SMB audio remain
unverified for this slice.

Next review **scrubbing the current track from the iPad playback bar**.
Preserve paused state and use the chosen position for local resume.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — playback bar artwork

The iPad playback bar shows a 36-point cover for the playing edition.
It resolves the cover reference from the current snapshot and reuses the
verified local artwork loader and decoded-image cache used by Albums.
The music note appears when the album or its cover is unavailable. The
album shortcut and playback controls retain their existing behavior.

The 9 focused tests, 317 Debug tests, 306 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-player-cover-{focused,debug,release,build,ios}.log`.
A disposable iPad Simulator rendered verified artwork and the music-note
fallback for both absent and damaged covers, with the album filtered out
of the browser. The fixture simulated playback. Physical iPad playback
remains unverified for this slice.

Next review **showing elapsed time and duration in the iPad playback
bar**. Reuse the current player’s time sampling and keep the controls
compact. The latest packaged Mac app is Music Library 0.72 build 73
with SQLite schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — playing album shortcut

The iPad playback bar shows the playing album and edition under the track
title. Tap the title area to open that edition using the same catalogue
route as the album grid and list. The shortcut uses the stable album ID
and works when the search or favourites filter hides the album. It
replaces the visible album detail and preserves the Albums back route.
When the playing album is already open or absent from the current
snapshot, the title stays visible without a navigation affordance.

The shared playback controller saves album context only after audio
starts. The existing controller tests exercise successful replacement,
failed and cancelled opens, distinct IDs for identical titles, and
clearing context when playback ends.

The 29 focused tests, 317 Debug tests, 306 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-playing-album-{focused,debug,release,build,ios}.log`.
A disposable Simulator fixture invoked the shortcut action from a search
with no matches and from another album. Both landed on the playing album
with the Pause action still visible. The fixture simulated playback and
invoked the action programmatically. Touch and physical iPad playback
remain unverified for this slice.

Next review **showing the playing album's verified cover in the playback
bar**. Reuse the offline cover loader and keep the music-note fallback.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion playback bar

The iPad companion keeps the active track and Pause or Resume in a compact
bar across Albums and album details. Opening progress and cancellation
are available there too. The bar is hidden when idle and reserves space
below the scrolling content. Both the bar and track row use the same
playback controller and save a usable playhead locally on pause.

The 29 focused tests, 317 Debug tests, 306 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-companion-player-bar-{focused,debug,release,build,ios}.log`.
The disposable iPad Simulator showed Pause in Albums and Resume in album
detail, with the last of 18 synthetic tracks fully visible above the bar.
The fixture simulated playback state. Touch interaction, mapped audio and
physical iPad playback remain unverified for this slice.

Next review **adding album context to the playback bar and opening the
playing album from it**. Use stable catalogue IDs and keep the current
session active during navigation. The latest packaged Mac app is Music
Library 0.72 build 73 with SQLite schema 17. See the [migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion album grid

The iPad Albums toolbar offers Automatic, Grid, and List. Automatic
selects the artwork grid at regular width and the list at compact width
or accessibility text sizes. The choice is stored on the device. Both
layouts use the same album destinations, search, favourites, recently
played grouping, update action, and verified cover loader.

The 28 focused tests, 316 Debug tests, 305 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. A disposable iPad
Simulator showed the offline automatic grid and the list after relaunch
with an explicitly stored preference. The layout policy test covers
compact width, accessibility text sizes, and explicit overrides.
Physical iPad and interactive toolbar selection remain unverified.
Logs are at `/private/tmp/musiclibrary-companion-grid-{focused,debug,release,build,ios}.log`.

Next review **keeping playback controls accessible while browsing the
companion catalogue**. Reuse the existing playback controller without
adding another player. The latest packaged Mac app is Music Library 0.72
build 73 with SQLite schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion offline cover display

Albums and album details show verified cached covers. The cover view
loads visible thumbnails off the main actor and shares decoded images
through a small digest-keyed cache. Missing and damaged covers use a
placeholder. A successful refresh restarts visible cover loads even when
it repairs the same publication. Rendering uses the device cache.

The 36 focused tests, 315 Debug tests, 304 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. The disposable iPad
Simulator exercised the Albums list offline in light and dark mode with
valid, absent and damaged covers. A temporary launcher verified the actual
album detail view with the same cache fixture. Logs are at
`/private/tmp/musiclibrary-companion-cover-ui-{focused,debug,release,build,ios}.log`.
Physical iPad and live SMB remain unverified.

Next **review an artwork-led album grid for the companion** under
BUILD_PLAN.md §12.14. Reuse the existing cover loader and preserve the
compact list option. The latest packaged Mac app is Music Library 0.72
build 73 with SQLite schema 17. See [the cover protocol](IMPLEMENTATION_SPEC.md#companion-cover-thumbnails).

## Previous resume — companion thumbnail cache

The companion decodes optional cover references and checks their digest,
size, JPEG dimensions, and per-publication budgets. It reuses verified
local blobs or stages missing bytes under the existing source lease.
Refresh commits the active manifest after the cover set is ready and
prunes obsolete regular files after activation. Failed activation retains
the prior catalogue and removes newly created cover files. An explicit
refresh can repair thumbnails at the same publication.

The local catalogue opens independently of missing or damaged covers.
`SnapshotClient.localCoverData(for:)` provides bounded verified local reads
for the next UI slice. Disposable fixtures cover the Mac-produced wire
format, corrupt and unsafe input, size and count budgets, offline reuse,
same-publication repair, rollback, and pruning.

The 34 focused tests, 315 Debug tests, 304 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-companion-thumbnail-cache-{focused,debug,release,build,ios}.log`.
Physical iPad and live SMB refresh remain unverified.

Next **render verified local thumbnails in Albums and album details**,
including a placeholder for missing data and a disposable offline
simulator fixture. The latest packaged Mac app is Music Library 0.72 build
73 with SQLite schema 17. See [the cover protocol](IMPLEMENTATION_SPEC.md#companion-cover-thumbnails).

## Previous resume — Mac thumbnail publication

The Mac captures selected front-cover paths for published albums with the
catalogue revision and JSON. A background worker stages bounded JPEGs from
the flat managed artwork store while catalogue admission is held. The
publication writes and verifies digest-addressed blobs before committing
the manifest. Cleanup protects covers referenced by the current and
retained snapshots, and skips pruning if a retained payload is invalid.

Temporary fixtures cover orientation, source metadata removal, privacy,
duplicate bytes, an oversized source, legacy and linked paths, missing and
non-front covers, same-revision changes, corrupt blob repair, failure before
activation, and retention. The Mac uses POSIX canonical paths for directory
opens while keeping no-follow checks on artwork and shared blobs.

The 53 focused tests, 311 Debug tests, 300 Release tests, Swift build and
whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-mac-snapshot-artwork-{focused,debug,release,build}.log`.
Live SMB publication remains unverified.

Next **verify, cache, and repair thumbnails on the companion before
activating a snapshot**, using the [cover protocol](IMPLEMENTATION_SPEC.md#companion-cover-thumbnails).
After that, render verified offline covers. The latest packaged Mac app is
Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion thumbnail design

The [companion cover protocol](IMPLEMENTATION_SPEC.md#companion-cover-thumbnails)
extends the existing v1 JSON with optional per-album digest and byte-count
references. Mac publication will generate bounded JPEGs from selected
managed front covers, verify them on the share before activation, and
protect blobs referenced by retained snapshots. The companion will verify
and cache the referenced bytes before switching manifests. Offline rendering
uses the local cache and a placeholder for an unavailable cover.

This was a design slice. Documentation references and whitespace were
checked. The app continues to publish and consume the current JSON format.

Next **implement Mac thumbnail capture, generation, and verified
publication**, including retention and a disposable managed-artwork
fixture. Companion cache adoption and rendering follow that slice.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite
schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion album artist credits

The scoped v1 publication now includes an optional `albumArtist` display
string. It reuses the Mac's batched credit query for recorded credit order
and credited-name overrides. The iPad displays the string in album rows and
detail and supports artist search. Older snapshots decode as before.
Artist names appear after publication from the updated Mac app and refresh
on the companion.

The artwork audit found that selected front covers are stored as local
paths, with managed and legacy files possible. The current publication
contains catalogue JSON only. Temporary tests verify artist ordering,
legacy search, Mac-only credit exclusion, and artwork path privacy.

The 23 focused tests, 309 Debug tests, 298 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. A disposable simulator
displayed the credited artist beneath its album title and kept the
uncredited row compact. Physical iPad and live SMB remain unverified.
Logs are at `/private/tmp/musiclibrary-companion-album-artists-{focused,debug,release,build,ios}.log`.

Next **design publication of verified, bounded thumbnails for selected
managed front covers** under BUILD_PLAN.md §12.14. Cover delivery must
preserve offline cache validation and keep Mac paths private. The latest
packaged Mac app is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion Albums and Settings

The Pad shell opens into Albums with search, favourites, recently played,
and an update action when a newer snapshot is available. With no cache, it
offers Settings as the connection entry point. The Settings sheet owns the
shared-catalogue controls, playback mappings, device-local statistics,
clear-data confirmations, and folder importer. The library shell keeps the
active catalogue and playback services across presentation and dismissal.

The iPad app target now embeds `MusicReadOnlyClient.framework` alongside
the shell framework. A disposable simulator launch exposed the missing
runtime dependency despite a successful compile.

The 22 focused tests, 307 Debug tests, 296 Release tests, Swift build,
iOS Simulator build and whitespace checks passed. A disposable iPad
Simulator opened two synthetic albums offline and showed the setup
entry point when launched without the cache. Interactive Settings,
physical iPad and live SMB use remain unverified. Logs are at
`/private/tmp/musiclibrary-companion-settings-{focused,debug,release,build,ios}.log`.

Next **audit the companion snapshot fields for artist and artwork browsing**,
starting with album credit names under BUILD_PLAN.md §12.14. The latest
packaged Mac app is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — named companion playback folders

The prior companion payload exposes root IDs on track assets. The Mac now
publishes an optional `playbackRoots` array with IDs and display names for
NAS / iPad roots in the existing v1 payload. The projection excludes
Mac-only roots, Mac paths, bookmarks and volume identifiers. Labels that
look like local paths use the companion's fallback label.

The Pad shell offers **Choose Folder** or **Change Folder** for each root
and saves the selection under the existing ID. Legacy payloads infer
unnamed choices from asset references. Saved mappings outside the current
snapshot stay available for removal. Folder names appear after publication
from the updated Mac app and an iPad refresh.

Temporary fixtures verify scoped publication, path privacy, rename
identity and legacy decoding. The 21 focused tests, 307 Debug tests,
296 Release tests, Swift build, iOS Simulator build and whitespace checks
passed. Logs are at `/private/tmp/musiclibrary-companion-named-roots-{focused,debug,release,build,ios}.log`.
Interactive picker use on a physical iPad and live SMB remain unverified.

Next review **moving companion connection setup and device-local statistics
into Settings** under BUILD_PLAN.md §12.14. Keep the cached library visible
on launch. The latest packaged Mac app is Music Library 0.72 build 73 with
SQLite schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion playback interruption recovery

The companion samples the active playhead in memory. Decode errors,
unsuccessful completion, and a failed resume retire the player and report
the last usable position. The Pad shell records it in device-local
preferences and checks playback folders again. An interruption before a
usable sample leaves the prior saved position available. A successful
completion clears the track's position. Near-end positions remain usable
as long as they are before the track's duration.

The silent WAV regression drives both AVAudioPlayer end callbacks,
simulates a reset playhead and failed resume, retries the saved position,
and verifies that retired-player callbacks leave the retry active. The
fixture simulates reported failures. Physical iPad playback, live SMB
disconnects and silent stalls remain unverified.

The 21 focused tests, 305 Debug tests, 294 Release tests, Swift build, iOS
Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-companion-playback-interruption-{focused,debug,release,build,ios}.log`.

Next review **published playback root names and the companion root picker**
against BUILD_PLAN.md §12.14. Audit which fields the published snapshot
already contains before changing its contract. The latest packaged Mac app
is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion background audio opening

`CompanionPlaybackController` now opens and prepares mapped audio on a
serial background queue. The Pad shell shows the pending track and offers
**Cancel Opening**. The active track and browsing remain available while a
replacement opens. A successful replacement records the previous playhead
at handover. A cancelled open drains the outstanding filesystem call
before admitting another start, then releases any prepared player and its
folder grant.

The companion shell tests gate the preparation step through success,
failure and cancellation. They check duplicate refusal, current-track
preservation and the replacement callback. The background loader also
refuses a symlink to a file outside a disposable mapped folder. The 20
focused tests, 304 Debug tests, 293 Release tests, Swift build, iOS
Simulator build and whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-companion-audio-opening-{focused,debug,release,build,ios}.log`.
Live SMB timing and physical iPad playback remain unverified.

Next review **companion error and resume behaviour when active playback
stops decoding after a mapped folder disconnects**. The latest packaged
Mac app is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion playback folder availability

The Pad shell checks saved playback folders in the background on launch,
foreground entry, and through **Check Playback Folders**. Offline and
unmapped roots are distinguishable in album detail, and an unavailable
folder keeps its saved mapping. Playback opens eligible assets through the
resolved root and retains security-scoped access until player teardown.

The disposable WAV fixture covers an unreadable bookmark, a removed
bookmarked folder, reconnecting a legacy path, and selecting a replacement
bookmark. Checks re-read filesystem availability each time to avoid stale
URL resource values. The fixture verifies mapping preservation and the
resolved audio bytes. The 26 focused tests, 302 Debug tests, 291 Release
tests, Swift build, iOS Simulator build and whitespace checks passed.
Logs are at `/private/tmp/musiclibrary-companion-playback-roots-{focused,debug,release,build,ios}.log`.
Live SMB playback and physical iPad access remain unverified.

Next review **companion playback startup responsiveness when opening and
preparing an audio file from a slow mapped root**. The latest packaged Mac
app is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion saved sharing folder recovery

The Pad shell opens its verified local catalogue before resolving the saved
sharing folder on a background task. If the folder is unavailable or its
bookmark cannot be resolved, the catalogue remains browseable and the shell
offers retry or reselection. The companion also retries on foreground entry.
`SnapshotSourceStore` keeps the existing minimal bookmark format, holds
security-scoped access during creation and validation, and updates a stale
resolved bookmark only if the saved selection still matches it.

Temporary fixtures reopen a persisted bookmark in a new store, remove the
source or corrupt its bookmark, verify cache preservation, and refresh from
a replacement folder. The 25 focused tests, 301 Debug tests, 290 Release
tests, Swift build, iOS Simulator build, and whitespace checks passed.
Logs are at `/private/tmp/musiclibrary-companion-bookmark-{focused,debug,release,build,ios}.log`.
A real iPad Files-provider grant and live SMB reconnection remain unverified.

Next review **companion SMB playback-root availability when a saved mapping
cannot be reopened**, using disposable roots and audio fixtures. The latest
packaged Mac app is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion background snapshot refresh

`SnapshotRefresh` runs download, verification and activation off the main
actor and returns the verified decoded catalogue to the Pad shell. The shell
shows progress, prevents duplicate refresh and source changes, and keeps
the current catalogue and local playback preferences available. The shell
also opens the local snapshot and reads published manifests off the main
actor. Superseded manifest probes cannot set the update indicator.

A gated fixture uses temporary publications to verify the progress state,
duplicate refusal, successful replacement and checksum-failure fallback.
The 24 focused tests, 300 Debug tests, 289 Release tests, Swift build and
`git diff --check` passed. The iOS Simulator target compiled with signing
disabled. Logs are at `/private/tmp/musiclibrary-companion-background-refresh-{focused,debug,release,build,ios}.log`.
Interactive simulator, physical iPad and live SMB behaviour were outside
this validation.

Next review **persisted snapshot source bookmark access after relaunch**.
Use disposable source folders and check that failures leave the offline
catalogue browseable. The latest packaged Mac app is Music Library 0.72
build 73 with SQLite schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion snapshot cache retention

`SnapshotClient` keeps the active local payload and prunes obsolete snapshot
files after verification and atomic manifest activation. Cleanup covers both
numeric and checksum-based names. It skips unrelated files, directories and
symbolic links. Failed and skipped refreshes bypass cleanup. Pruning is
best-effort and retries on a later verified activation. The client refuses
to refresh from its own cache directory, including a symbolic-link alias.

Temporary fixtures verify legacy cache migration, removal of superseded
payloads, offline reopen, preservation on failed refresh, and unchanged
sharing folder contents. The 23 focused tests, 299 Debug tests, 288 Release
tests, Swift build and `git diff --check` passed. Logs are at
`/private/tmp/musiclibrary-companion-cache-retention-{focused,debug,release,build}.log`.

Next review **companion refresh responsiveness with slow or large snapshots**.
The Pad shell currently performs refresh synchronously. Use a disposable
fixture to exercise progress and repeated submission while preserving
verified offline browsing. Physical iPad and live SMB checks remain deferred.
The latest packaged Mac app is Music Library 0.72 build 73 with SQLite schema
17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion snapshot cache repair

Manual refresh can restore a missing or damaged local payload while the
selected source still advertises the same publication. The published
checksum must match the active cache manifest, and the remote payload must
pass checksum and catalogue validation before activation. A healthy cache
at that publication needs no copy. The companion still refuses older
publications from the same source. Its refresh failure message distinguishes
a loaded fallback from the case where no usable snapshot is displayed.

Disposable tests remove or damage the cached payload, try an older
publication and conflicting or corrupt source data, then verify successful
repair from the original publication. They verify that failed attempts
preserve the active manifest.

The 21 focused tests, 297 Debug tests, 286 Release tests and Swift build passed.
Whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-companion-cache-repair-{focused,debug,release,build}.log`.

Next review **local snapshot retention after verified activation**. Physical
iPad and live SMB checks remain deferred. The latest packaged Mac app is
Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — companion snapshot source switching

The companion records a device-local fingerprint of the selected folder
path with the active cache manifest. It compares publication numbers only
for that source. A different folder can install a verified lower or equal
publication number. Local payloads use their verified checksum in the
filename, and the active manifest switches only after checksum and catalogue
validation. Legacy numeric caches remain readable and gain attribution on
the next verified refresh.

Selecting another folder leaves the previous verified snapshot usable until
refresh succeeds. The companion labels the previous snapshot when the
selected folder differs. Temporary tests cover lower and equal sequences,
same-named payloads, failed checksum and schema validation, same-source
downgrade refusal and migration from the old cache layout.

The 20 focused tests, 296 Debug tests, 285 Release tests and Swift build passed.
Whitespace checks passed. Logs are at
`/private/tmp/musiclibrary-companion-source-switch-{focused,debug,release,build}.log`.

Next address **same-publication repair of a missing or damaged local payload**.
Physical iPad and live SMB checks remain deferred. The latest packaged Mac
app is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA4 shared snapshot freshness

Restore and reset invalidate automatic snapshot freshness independently of
the SQLite revision. Invalidation persists across Mac relaunch until a
successful publication. Shared manifests order publications within the
destination and carry the captured catalogue revision separately. Changed
content can advance publication order when SQLite revisions repeat or move
backwards. Identical content reuses its publication number. The companion
detects freshness by manifest order and caches the same bytes it decoded.

The published JSON uses the existing companion v1 schema version 10. SQLite
and standalone JSON exports retain schema 17. Temporary tests restore a
same-revision catalogue with a different title and flush its shared snapshot,
publish behind a higher legacy revision, and verify companion refresh with
an older source file timestamp.

The 19 focused tests, 294 Debug tests, 283 Release tests and Swift build passed.
Whitespace and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra4-snapshot-freshness-{focused,debug,release,build}.log`.

Next review **companion cache behaviour when the selected sharing folder
changes**. Each destination has an independent publication sequence. Physical
iPad and live SMB checks remain deferred. The latest runnable packaged Mac
app is Music Library 0.72 build 73 with SQLite schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA4 Mac maintenance feedback

The Mac window now distinguishes waiting for existing catalogue work,
exclusive maintenance and recovery requiring review. The window points
users to retry after maintenance or to Backup & Restore when review is
required. Settings distinguishes an active transfer that is still draining
catalogue work from a running transfer. Feedback observes the admission
coordinator independently of transfer queue position.

The Debug-only maintenance fixture holds an ordinary reader, restores a
real archive against a disposable SQLite catalogue, and releases the reader
on demand. Service regressions check the published drain, exclusive, open
and review-required phases.

The 67 focused tests, 292 Debug tests, 281 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra4-maintenance-feedback-{focused,debug,release,build}.log`.
The signed Debug fixture launched and created its temporary catalogue. Native
verification stopped because Computer Use reported `cgWindowNotFound` while the
fixture was running, including after retries by bundle ID and app path.

Next review **snapshot publication freshness after a same-revision restore**.
Automatic publishing currently compares revision numbers, which can repeat
after replacement. The latest runnable packaged app is Music Library
0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA4 SQLite replacement safeguards

Complete archive and database-only restore now require a successful SQLite
truncate checkpoint and acknowledged close before replacing the database.
The checkpoint and close run in one database actor call. A blocked checkpoint
leaves the live connection available, and a closed actor rejects later work.
Rollback explicitly closes any opened replacement before moving files. Both
paths retain their exclusive admission, recovery verification and rollback
policies.

Temporary fixtures pin a second SQLite reader during a live edit on each
restore path. They verify that replacement refuses while the checkpoint is
blocked, the live catalogue stays writable, and retry succeeds after closing
the reader. A persistence test checks that a retained closed actor refuses
reads, edits and backup creation while the file can be opened normally.

The 52 focused tests, 292 Debug tests, 281 Release tests and Swift build passed.
Whitespace and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra4-sqlite-close-{focused,debug,release,build}.log`.

Next review **Mac maintenance busy and retry feedback** and the disposable
native recovery workflow. The latest runnable artifact is Music Library
0.72 build 73 with schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA4 master backup revision coherence

Database-only master backup creation takes the SQLite copy before determining
its revision. The copy is opened read-only and immutable, and its revision
supplies the final filename and manifest. The payload checksum and backup
format are preserved. Temporary filename uniqueness is independent of revision,
and a manifest write failure removes the unpublished copy where possible.
Existing backups continue through the same verification path.

The focused regression updates the album immediately before and after the
SQLite copy. It verifies that the filename and manifest use the revision in
the payload and that the backup contains the captured edit. Queue and restore
fixtures continue to exercise the public backup path.

The 51 focused tests, 290 Debug tests, 279 Release tests and Swift build passed.
Whitespace and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra4-master-coherence-{focused,debug,release,build}.log`.

Next review **checkpoint and connection-close safeguards** before restore
replaces a SQLite file. Preserve verified recovery archives and rollback.
The latest runnable artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA3 explicit FLAC write-back

The Mac carries the installation identity from the FLAC preview into the
explicit Back Up and Write action. Execution checks it under ordinary catalogue
admission and refuses a second active writer in the same store. Admission stays
held through detached backup, source replacement and journal completion, even
when the caller cancels. A restore or reset waits for the worker to finish.
Coverage is 112 of 125 LibraryStore declarations.

The disposable regression gates a real synthetic FLAC write, starts restore,
and cancels the write caller. It verifies that new writes refuse during drain,
the original bytes are backed up, the final journal is retained, and the
completed write remains after same-revision restore. A prior approval refuses
without creating a new batch. The Mac sheet compiled; native interaction was
outside this verification.

The 57 focused tests, 290 Debug tests, 279 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra3-flac-write-{focused,debug,release,build}.log`.

Next address **master backup manifest revision coherence**. Derive the revision
from the captured SQLite payload and verify it under interleaved catalogue
edits. The latest runnable artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA3 destructive Settings approvals

Settings now retains the catalogue installation used for permanent album and
playlist removal, cleanup preview, typed reset and both restore pickers and
confirmations. Replacing the catalogue dismisses stale reviews. Permanent removal
validates inside ordinary admission, while cleanup, reset and both restores
check identity when their transfer queue turn starts, before staging, recovery
writes or the exclusive reservation. Programmatic queued requests without an
explicit identity bind to the installation at submission.

The temporary regression holds a same-revision restore in final publication
while four destructive operations queue. All refuse after the installation
changes. Old permanent-removal approvals also refuse, leaving deleted records
and the revision intact. Current-installation removal and cleanup still work.
Native Settings dialog interactions were not exercised.

The 50 focused tests, 289 Debug tests, 278 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra3-maintenance-approval-{focused,debug,release,build}.log`.

Next review **explicit FLAC execution**. Carry the approved preview's identity
to execution, define the admission lifetime and preserve the existing opt-in
backup and journal protections. The latest runnable artifact is Music Library
0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA3 deferred metadata and file actions

Import MusicBrainz selection and field application, physical album creation
and its inline location creation, relink confirmation and replacement-file
selection now carry their originating installation identity. Music folder
registration, permission renewal, root and subfolder scan start, and album
artwork selection do the same. The store validates identity inside admission
before database changes, downloads, bookmark work or managed file copies.
Scan startup releases its admission if the identity check refuses.
Read-only previews and sharing preferences have separate lifetimes.

The temporary regression restores the same revision, verifies refusal of
old actions and that the revision and proposal state remain intact, then
applies metadata and adds an album using the current identity. The Mac
picker and sheet wiring is compiled. Native picker interactions have not
been exercised.

The 65 focused tests, 288 Debug tests, 277 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra3-deferred-intents-{focused,debug,release,build}.log`.

Next guard **destructive Settings approvals and queued maintenance requests**
that can outlive their originating installation. Explicit FLAC execution
still has a separate boundary. The latest runnable artifact is Music Library
0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA3 catalogue installation identity

LibraryStore now publishes a session-local installation identity distinct
from its revision. Successful restore, committed reset and incomplete rollback
change the identity. Ordinary edits and successful rollback preserve it.
The Mac clears catalogue routes and drafts, rebuilds catalogue workspaces
and player presentation, and retains the Settings transfer state and playback
controller. Native window and sheet behaviour still needs an interactive check.

Import attachment captures the installation identity when it previews the
file pairing. Both entry points carry it into the admitted attachment write.
The disposable regression restores an identical revision by both restore
paths, checks that the prior attachment intent refuses without a write,
then re-previews and attaches against the new installation. Existing fixtures
check that successful rollback preserves identity and reset changes it.

The 50 focused tests, 287 Debug tests, 276 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra3-installation-{focused,debug,release,build}.log`.

Next guard **other deferred catalogue intents**, beginning with MusicBrainz
selections and relink or file-picker callbacks that can outlive an installation.
Explicit FLAC execution still has a separate boundary. The latest runnable
artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 exclusive database-only restore

Database-only restore copies the selected SQLite payload into disposable staging
and verifies it against its manifest under the transfer queue. It then drains
ordinary catalogue users and holds exclusive admission through checkpoint,
verification of the retained previous database, installation or rollback, and
final catalogue and search publication. Cancellation is honoured before
replacement. Once replacement begins, the final refresh is awaited even if
the caller cancels. Incomplete rollback closes admission for review. Coverage
is 111 of 125 LibraryStore declarations.

The disposable regression verifies that the retained previous database
contains the last admitted edit, later edits refuse during the reservation,
and publication completes after cancellation during refresh. It verifies the
original backup and checks that current artwork and source audio bytes are
unchanged. Existing tests cover malformed backups, installation faults,
rollback, and review-required refusal.

The 55 focused tests, 286 Debug tests, 275 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-master-restore-{focused,debug,release,build}.log`.

Next review **catalogue installation identity and stale UI intents** that
outlive a catalogue scope. Restoring a backup can repeat an earlier revision.
Explicit FLAC execution still has a separate boundary. The latest runnable
artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 exclusive complete archive restore

Complete archive restore validates and stages the selected archive after its
transfer queue turn. It then drains catalogue users before capturing and
verifying the recovery archive. One context covers the checkpoint, database
and artwork replacement, rollback if needed, and final catalogue and search
publication. Cancellation is checked before replacement and cannot skip the
final refresh after replacement begins. Incomplete rollback retains the
verified archive and closes ordinary admission for review. Coverage is 110
of 125 LibraryStore declarations.

The disposable interleaving test verifies drain, edit refusal, preservation
of the last admitted edit and original artwork in the recovery archive, and
publication of the restored state after cancellation during refresh. The
existing rollback fixtures exercise installation and copy failures, retries,
and review-required refusal.

The 54 focused tests, 285 Debug tests, 274 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-archive-restore-{focused,debug,release,build}.log`.

Next extend **exclusive admission through database-only restore**. Preserve
the verified backup, the retained previous database and current managed
artwork and source audio. Installation epochs and explicit FLAC execution
have separate boundaries. The latest runnable artifact is Music Library 0.72
build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 exclusive catalogue reset

Reset keeps one exclusive catalogue context after its transfer queue turn.
The exact RESET confirmation still happens before queueing. The context
covers recovery archive verification, managed artwork displacement,
root-preserving SQL reset, rollback if needed and final publication.
After commit, refresh is awaited even if the caller cancels. Coverage is
109 of 125 LibraryStore declarations.

Reset prepares an empty managed artwork directory before committing. If the
reset fails, the original directory is restored. If that rollback also fails,
admission enters review-required state and the verified archive and displaced
artwork are kept. Disposable tests exercise drain, cancellation during final
refresh, artwork rollback and failure requiring review. The existing reset
fixture checks exact confirmation, registered roots and source audio bytes.

The 50 focused tests, 284 Debug tests, 273 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-reset-{focused,debug,release,build}.log`.

Next extend **exclusive admission through complete archive restore**, including
installation, rollback and reload. Restore still releases the capture
reservation before installation. Database-only restore and explicit FLAC
execution have separate boundaries. The latest runnable artifact is Music
Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 exclusive catalogue cleanup

Cleanup now acquires its transfer queue turn before reserving exclusive
catalogue admission. One context covers recovery archive capture and
verification, the cleanup transaction, refresh and status publication.
Cancellation is checked before the transaction. After commit, the refresh
is awaited under the same context even if the caller cancels. Coverage is
108 of 125 LibraryStore declarations.

The temporary fixtures verify that cleanup waits for admitted writes and
includes those writes in the recovery archive. New edits and previews refuse
during the reservation. Cancelling during the committed refresh still
publishes the catalogue before reopening. A missing managed artwork fixture
checks that archive failure leaves eligible records intact and releases both
admission and the queue.

The 43 focused tests, 282 Debug tests, 271 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-cleanup-{focused,debug,release,build}.log`.

Next extend **exclusive admission through catalogue reset** and reuse the
archive context. Preserve exact typed confirmation, existing rollback and
registered roots. Reset and restore still release archive admission before
their installation work. The latest runnable artifact is Music Library 0.72
build 73 with schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 complete archive capture

Complete catalogue export and local recovery archive creation now drain
ordinary catalogue users inside their transfer queue turn. Exclusive admission
covers the database and artwork reads and final archive publication. The
archive name, manifest revision and recorded artwork paths come from the
staged SQLite payload. Metadata inspection and database verification open
the payload read-only and immutable. The v1 archive format is preserved.
This brings coverage to 107 of 125 LibraryStore declarations.

The temporary SQLite regression holds an ordinary reader, observes archive
drain, and attempts catalogue and artwork edits before and during exclusive
capture. It verifies that the manifest revision and artwork path agree with
the archived SQLite payload, checks copied artwork bytes, and retries an
edit after admission reopens. Recovery fixtures also exercise creation of
pre-operation archives during reset and restore.

The 43 focused tests, 280 Debug tests, 269 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-archive-capture-{focused,debug,release,build}.log`.

Next extend **exclusive admission through cleanup**, reusing one context for
its recovery archive, cleanup write and reload. The local archive reservation
currently ends before cleanup, reset or restore continues. Database-only
backup still reads revision separately before backup. The latest runnable
artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 queued snapshot and master-backup capture

Snapshot serialization and master backup now acquire ordinary catalogue
admission after their transfer queue turn. This brings coverage to 106 of 125
LibraryStore declarations, including the pending-publication flush that
delegates to the queued snapshot path. Snapshot releases admission once it
has the revision and JSON values. The master backup holds admission through
the awaited detached worker and retention. The queue still covers the full
operation and status updates.

The temporary fixture regression gates the queue and the detached backup
worker. It verifies that a waiting request holds no admission, a running
backup holds admission through cancellation, and synthetic maintenance waits
for it. A queued snapshot and a new backup refuse during maintenance without
creating output. After maintenance, the fixture verifies the backup manifest,
checksum and captured album, and successfully publishes a snapshot. The
fixture uses a disposable destination and skips persistent backup preferences.

The 41 focused tests, 279 Debug tests, 268 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-queued-capture-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next review **complete archive capture**, including coherent database and
managed artwork capture. The existing database-only backup revision and copy
are still separate database calls. Production restore and reset still use the
transfer queue. The latest runnable artifact is Music Library 0.72 build 73
with schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 catalogue previews and exports

Cleanup preview, FLAC tag-write preview and JSON and CSV exports now use
catalogue admission, bringing coverage to 102 of 125 LibraryStore declarations.
FLAC preview retains one scope across all tracks and reuses the per-track
playback lookup with its admitted database and refresh context. JSON and CSV
exports hold admission through the atomic destination write.

The temporary SQLite regression holds tag preview in root refresh and verifies
that maintenance waits and refuses new previews and exports. A rejected JSON
export preserves the existing file and a rejected CSV export creates no file.
After admission reopens, cleanup preview and both exports succeed without
changing the catalogue revision. The tag preview fixture uses a root without
a usable grant. Source tag handling is exercised independently by the existing
FLAC fixture tests.

The 23 focused tests, 278 Debug tests, 267 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-previews-exports-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next review and scope **queued snapshot and master-backup capture**. Keep the
transfer queue first and track the database lifetime through detached work.
Complete archive capture, destructive recovery and explicit FLAC execution
need separate boundary reviews. Production restore and reset still use the
transfer queue. The latest runnable artifact is Music Library 0.72 build 73
with schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 missing assets and relink decisions

Missing-asset confirmation and reference removal and relink proposal creation,
application and dismissal now use catalogue admission, bringing coverage to
98 of 125 LibraryStore declarations. Relink creation and application reuse
one scope through root refresh and security-scoped replacement verification.
Application continues with its admitted database through availability refresh
and catalogue publication.

The temporary SQLite regressions hold missing-asset decisions in their final
refresh and relink requests in root refresh. They verify that maintenance
drains and rejects new decisions. Both missing-asset actions preserve the
track and resolve the review. Relink requests without a usable root grant
preserve the stored asset path and proposal, and explicit dismissal works
once admission reopens. Successful replacement with a live picker grant was
outside these fixtures.

The 21 focused tests, 277 Debug tests, 266 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-relink-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **cleanup and FLAC tag-write previews and JSON and CSV exports**.
Production restore and reset still use the transfer queue. The latest runnable
artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 album creation and artwork

Album creation, explicit artwork import and artwork migration now use catalogue
admission, bringing coverage to 93 of 125 LibraryStore declarations. The scope
covers managed file work, SQL writes, cleanup on failed writes and refresh.
Physical album entry and import review share the provider cover download and
managed copy implementation. Their request headers and database workflows are
preserved. Local artwork import and migration keep their security-scoped access
requirements. Album creation still returns the saved album if refresh fails
after commit.

The temporary SQLite regression holds a stubbed physical-album download and
the final active search refresh. It checks that maintenance waits and rejects
new album creation and artwork operations during drain. It checks cover
publication and release provenance on success, and managed file cleanup on
transaction failure. It uses synthetic cover bytes and exercises local artwork
entry points at the admission boundary without a live file-picker grant.

The 44 focused tests, 275 Debug tests, 264 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-album-artwork-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **missing-asset and relink decisions**, including shared root
refresh, security-scoped replacement checks and final publication. Production
restore and reset still use the transfer queue. The latest runnable artifact
is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 external metadata selection

Saving an import's MusicBrainz selection and explicitly applying its fields
now use catalogue admission, bringing coverage to 90 of 125 LibraryStore
declarations. Applying a front cover holds one scope through provider download,
temporary file cleanup, managed artwork copy, selection and proposal writes,
and any album cover registration and catalogue refresh. Provider search and
detail lookups continue to be independent of the catalogue.

The temporary SQLite regression suspends a stubbed cover request while
maintenance drains. It verifies rejection of new saves and applications,
continued admission during the final search refresh, and publication of the
managed cover on the created album. A stubbed 404 checks drain and unchanged
catalogue state on failure. No live provider was used.

The 35 focused tests, 274 Debug tests, 263 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-external-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **album creation and explicit artwork import and migration**,
including the physical-album provider cover download and its managed copy.
Production restore and reset still use the transfer queue. The latest runnable
artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 import proposal decisions and preview

Proposal status changes, confirmation, attachment and composite preview
now use catalogue admission, bringing coverage to 88 of 125 LibraryStore
declarations. Confirmation and attachment hold their scope through reload
and active search. The folder artwork lookup used by preview and confirmation
receives the caller's admitted database. Confirmation keeps admission through
the optional managed artwork copy and catalogue registration.

The temporary SQLite regression checks preview track titles with unavailable
folder artwork, pauses confirmation during the final reload, and verifies
that maintenance waits. Status changes, attachment and preview refuse during
drain. The confirmed album publishes before maintenance starts, and a repeat
confirmation returns the same album without another revision. The fixture
uses synthetic metadata and requires no media or permission grant.

The 55 focused tests, 273 Debug tests, 262 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-proposals-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **external metadata selection saves and application**, including
the optional provider artwork download, managed copy and database writes.
Other managed artwork operations and queued recovery have separate lifetimes.
Production restore and reset still use the transfer queue. The latest runnable
artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 import metadata analysis and review reads

Import metadata analysis and six direct review reads now use catalogue
admission, bringing coverage to 84 of 125 LibraryStore declarations. Analysis
acquires admission before capturing the database and reuses its context for
root refresh and any nested reload. It retains admission through source
access, extraction, CUE metadata application, candidate writes and the
proposal rebuild. Direct candidate, proposal, missing-asset, attachment and
external selection readers each acquire admission before borrowing the database.

The temporary SQLite regression pauses analysis in a root status reload and
checks that maintenance waits, that new analysis and review reads refuse,
and that an unavailable root releases admission. It uses a root without a
bookmark and exercises the access failure path. The analysis continues to
require the existing scoped folder access for media extraction.

The 47 focused tests, 272 Debug tests, 261 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-import-review-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **import proposal decisions and composite preview**. In
particular, carry the same admitted database into the folder artwork lookup
used by proposal preview and confirmation. Provider operations, other artwork
work and queued recovery have separate lifetimes. Production restore and reset
still use the transfer queue. The latest runnable artifact is Music Library
0.72 build 73 with schema 17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 import scan lifetime

Import scan start by root or subfolder and retry now use catalogue admission,
bringing coverage to 77 of 125 LibraryStore declarations. Startup acquires
admission before borrowing the database, refreshes root access within that
scope and releases it on setup failure. Subfolder selection uses the same
refreshed roots for the longest matching root and containment checks.

A completion task assumes responsibility for admission release once the batch
exists. It waits for the detached worker to finish candidate and error writes,
batch completion, full-root reconciliation and security-scope cleanup.
Intermediate and final batch publication use the admitted database.
The completion task publishes and clears progress before releasing admission.
Cancel signals the worker during drain. Late progress callbacks check the
active worker and are ignored after cleanup.

A temporary SQLite regression uses a gated worker with the production
completion path. It checks that cancellation retains admission until worker
exit and publication, that both start methods and retry refuse during
maintenance, and that a retry failing permission validation releases the
startup lease. The fixture uses a synthetic root without a real picker grant.

The 55 focused tests, 271 Debug tests, 260 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-scan-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **import metadata analysis and direct review readers**, including
extraction, intermediate writes and proposal publication. Proposal confirmation
involving artwork, provider operations and queued recovery need separate
lifetime review. Production restore and reset still use the transfer queue.
The latest runnable artifact is Music Library 0.72 build 73 with schema 17.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 asset fingerprint verification

Fingerprint verification now holds one catalogue admission scope through root
refresh, candidate lookup, the awaited detached hash worker, fingerprint
writes and reload. This brings coverage to 74 of 125 LibraryStore declarations.
The worker receives value jobs and the store records its results within the
scope. File permission and hashing behavior use the existing implementation.

The new temporary SQLite regression supplies a gated detached worker to the
same orchestration used by the public call. It confirms that maintenance waits
during hashing and again during the final search refresh. A second fingerprint
request refuses while admission is draining. The fixture uses an empty candidate
set, while the hashing tests exercise the worker's file reads independently.

The 14 focused tests, 270 Debug tests, 259 Release tests and Swift build passed.
Whitespace, declaration inventory and audit link checks also passed. Logs are
at `/private/tmp/musiclibrary-ra2-fingerprints-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **import scan lifetime**, including start by root or subfolder and
retry. Start returns before the scan worker finishes, so admission must carry
through the detached scan, candidate writes, batch completion, reconciliation
and final publication. Review cancellation and progress callbacks as part of
that work. Metadata analysis, provider and artwork work and queued recovery
have separate lifetimes. Production restore and reset still use the transfer
queue. The latest runnable artifact is Music Library 0.72 build 73 with schema
17. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 storage roots and library health

Seven more declarations use catalogue admission, bringing coverage to 73 of
125. Storage root registration, rename, permission renewal, scope changes and
removal retain admission through their database work and any reload. Root
registration shares its scope with the final access refresh. Folder recovery
manifest reads acquire admission before capturing the database.

Library health retains one scope across root status updates, asset availability
checks and the final reload. The availability helper takes the caller's
database explicitly. The relink path continues to obtain the current database
for its availability refresh after applying a proposal. Relink admission
requires its own review.

The temporary SQLite regression pauses health recheck in the first reload after
a synthetic permission status change. It checks that maintenance waits for both
reloads, new root edits refuse while draining, and manifest reads refuse during
exclusive maintenance. After release the manifest shows the expected status,
unchanged references and a single revision increment, and root editing resumes.
The fixture uses a root without a bookmark and exercises the unavailable-root path.

The focused checks passed with 42 tests across ten suites. The full Debug
and Release suites passed with 269 and 258 tests respectively. The Swift
build, whitespace, declaration inventory and audit link checks passed.
Logs are at `/private/tmp/musiclibrary-ra2-roots-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **asset fingerprint verification**. Hold admission from root
refresh and candidate selection through the detached hash worker, database
writes and reload. Scans, metadata analysis, provider and artwork work and
queued recovery need separate migration. Production restore and reset still use
the transfer queue. The latest runnable artifact is Music Library 0.72 build 73
with schema 17. Native accessibility, NAS remount and device checks remain open.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 playback queries and root access refresh

Eight more declarations use catalogue admission, bringing coverage to 66 of
125 LibraryStore declarations. Playback album identity and track availability
acquire admission before capturing the database. Single-track, disc, playlist
and track-list lookups retain one scope through root access refresh and asset
resolution. Disc and playlist reads use their admitted database directly so
they can complete during maintenance drain. The playlist URL wrapper delegates
to the scoped playlist plan, whose value fields support checked Sendable
conformance. The nonthrowing track-list lookup keeps its empty-result fallback.

Root access refresh can update root status and reload the catalogue. Its
context-taking helper reuses the playback scope through writes, reload and
active search. Its public entry point acquires admission for other callers.
This migration leaves actual audio preparation and playback outside the
catalogue operation lifetime. The aggregate tag preview still calls the scoped
single-track resolver per track and needs a separate lifetime review.

The temporary SQLite regression covers disc and playlist calls. A synthetic
root with no bookmark triggers a status update and reload. The fixture pauses
the active search during reload and requests maintenance. New playback and root
refresh requests refuse while the admitted request drains through its nested
reads. The empty disc completes, and the playlist retains its usual error for
unavailable audio. No real media or permission grant is needed.

The focused checks passed with 32 tests across eight suites. The full Debug
and Release suites passed with 268 and 257 tests respectively. The Swift
build, whitespace, declaration inventory and audit link checks passed.
Logs are at `/private/tmp/musiclibrary-ra2-playback-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **remaining storage root operations, folder recovery manifest
reads and library health refresh**. Reuse the root refresh context for nested
reload and hold that scope through availability writes. Background scans,
fingerprinting, metadata analysis, provider and artwork work, and queued
recovery need their own migration. Production restore and reset still use the
transfer queue. The latest runnable artifact is Music Library 0.72 build 73
with schema 17. Native accessibility, NAS remount and device checks remain open.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 album lifecycle, lyrics and embedded metadata

Eight more declarations use catalogue admission, bringing coverage to 58 of
125 LibraryStore declarations. Album soft deletion, restoration and permanent
deletion use the shared edit scope, as do lyrics save and delete. Each
admitted edit holds the database through its reload and active search.
Embedded metadata and lyrics queries acquire admission before borrowing
the database. Now Playing reads the track and its lyrics under one scope
and preserves the missing-track result.

The temporary SQLite regression holds an album soft deletion at the active
search refresh. A synthetic maintenance reservation waits for the edit. It
refuses a restore, permanent deletion and lyrics deletion while draining.
The catalogue advances only for the admitted deletion. The test checks the
published deletion and refusal of direct lyrics, Now Playing lyrics and
embedded metadata reads during exclusivity. After maintenance releases,
the album returns to search with its stored lyrics, which can then be removed.

The focused checks passed with 40 tests across seven suites. The full Debug
and Release suites passed with 267 and 256 tests respectively. The Swift
build, whitespace, declaration inventory and audit link checks passed.
Logs are at `/private/tmp/musiclibrary-ra2-lyrics-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **playback identity, availability and URL resolution**. Review
the single-track, disc, track-list and playlist entry points together so
nested calls share the owning scope while reading the database and resolving
roots. Root updates, provider and managed artwork work, scans, fingerprinting
and queued capture/installation still have separate lifetimes. Keep
production recovery on its existing transfer coordination until every
holder is accounted for and tested. The latest runnable artifact is Music
Library 0.72 build 73 with schema 17. Earlier native accessibility, NAS
remount and device acceptance remain open. See [the migration inventory](CATALOGUE_USE_MIGRATION.md).

## Previous resume — RA2 playlist operations

Twelve playlist declarations now use catalogue admission, bringing coverage to
50 of 125 LibraryStore declarations. The shared edit scope includes playlist
creation, rename, deletion, restoration, permanent deletion, single and batch
track addition, item removal and all three move overloads. Each edit holds its
scope through reload and active search. The direct playlist-item reader captures
the database after admission. Playlist playback preparation has separate
resource lifetimes and remains listed in the migration inventory.

The temporary SQLite regression pauses batch addition during active search
refresh and requests a synthetic maintenance reservation. It checks that
maintenance waits for the admitted batch, that rename and reorder refuse
during the drain, and that a direct item read refuses during exclusivity.
Only the admitted batch increments the revision. Once maintenance releases,
retrying the same item IDs preserves the ordered duplicate tracks and leaves
the revision unchanged. Reordering then succeeds using the expected order.
The existing playlist suites cover stale and foreign reorder requests, batch
rollback and item identity.

The 21 focused tests passed across seven suites. The full Debug and Release
suites passed with 266 and 255 tests respectively. The Swift build, whitespace
check, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-playlist-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **album deletion and restoration, lyrics reads and edits, and
embedded metadata reads**. Use the existing scoped helpers and keep the
operation inventory current. Playback URL resolution, root operations, managed
artwork, provider work, scans, metadata analysis, fingerprints and queued
recovery remain separate lifetimes. Production restore and reset continue to
use the transfer queue. Recovery exclusion depends on migrating the remaining
holders and testing their interaction before enabling production reservations.
The latest runnable artifact is Music Library 0.72 build 73 with schema 17.
Earlier native keyboard, VoiceOver, NAS remount and device checks remain open.
See [the migration inventory](CATALOGUE_USE_MIGRATION.md) for current coverage.

## Previous resume — RA2 box sets, album placement and locations

Thirteen LibraryStore declarations now use catalogue admission, bringing the
total to 38 of 125. Box creation, empty-box deletion and restoration hold
admission through refresh. Album move, removal and both reorder overloads use
the same scope, including the reorder that checks the expected member order.
Box membership and album-placement reads borrow the database only after
admission. The location rename, move and delete methods use the shared edit
helper. Location creation uses the value-returning scoped helper and returns
its saved record after the reload completes. This preserves the existing
transaction and refresh behavior.

The new temporary SQLite regression pauses location creation during active
search refresh. It checks that a synthetic maintenance reservation waits,
that representative location and placement operations refuse without changing
the revision, and that an exclusive reservation blocks box-member reads.
After maintenance releases, the fixture moves an album into and out of its
box set and checks the resulting placement. Existing box-set and location
suites also cover stale reorder requests, location cycles and occupied
location safeguards.

Eight focused tests passed across three suites. The full Debug and Release
suites passed with 265 and 254 tests respectively. The Swift build, whitespace
check, declaration inventory and audit link checks passed. Logs are at
`/private/tmp/musiclibrary-ra2-placement-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

The [migration inventory](CATALOGUE_USE_MIGRATION.md) lists the scoped and
remaining methods. Next migrate **playlist edits and direct playlist
readers**, including all three move overloads and the batch-add refresh/retry path.
Playback URL resolution, album lifecycle edits, root operations, provider and
artwork work, scans, metadata and fingerprinting still need coverage. Production
restore and reset continue to use the existing transfer coordination. Broader
recovery exclusion depends on migrating all holders and testing interleaving
before connecting the reservation. Earlier native keyboard, VoiceOver, NAS
remount and device acceptance remain open. The latest runnable artifact is
Music Library 0.72 build 73 with schema 17.

## Previous resume — RA2 disc, track, alternate-title and contributor operations

This backend slice adds catalogue admission to 20 LibraryStore entry points,
bringing the total to 25 of 125 declarations. The latest runnable app is
Music Library 0.72, build 73, at `build/Music Library 0.72.app`, with schema 17.
Validation used temporary SQLite catalogues. No app artifact was requested.

The private `editCatalogue` helper holds the existing admission context from
before database capture through the edit, reload and active-query refresh.
Album update now uses that helper as well. Disc and track edits, alternate-title
addition/deletion, credit addition/update/deletion and contributor edits use
the same boundary. Creating a contributor and inserting its credit happen
inside one admission scope and retain the existing database transaction
boundaries. The direct readers for album/track credits, albums credited to a
contributor, alternate titles and artwork records use `withCatalogueUse`.
Artwork file writes, provider work and playlist track insertion are separate
entries in [the migration inventory](CATALOGUE_USE_MIGRATION.md).

The new temporary-database regression holds a track-credit edit during active
search refresh and requests a synthetic maintenance reservation. It confirms
the reservation waits for the edit, new representative detail reads and edits
refuse while draining, and the refused work leaves the revision and contributor
records unchanged. Credit updates and alternate-title writes succeed after
release. The fixture uses a checked continuation and bounded state waits.

Validation passed for the focused admission suite (5 tests), full Debug
(264 tests), full Release (253 tests), `swift build` and `git diff --check`.
The inventory matches all 125 declarations and the migration and audit links
resolve. Logs are at `/private/tmp/musiclibrary-ra2-detail-{focused,debug,release,build}.log`.
The existing AVMetadataItem deprecation remains.

Next migrate **box-set and location operations**, including album placement and
direct readers. Use the scoped helper for value-returning operations and preserve
each operation’s existing refresh boundary. Track the remaining artwork,
provider, metadata, scan, fingerprint, playback, playlist and transfer holders in
the inventory. Production restore/reset still uses the existing transfer
coordination, so the recovery exclusion gaps remain open. Enabling production
reservation depends on accounting for those remaining lifetimes and testing the
integration. Folder reassociation remains deferred. The keyboard, VoiceOver,
NAS/remount and device acceptance items in earlier handoffs are still open.

## Previous resume — RA2 scoped LibraryStore foundation and first read/edit slice

This is a **partial backend integration checkpoint**. Latest runnable artifact remains **Music Library 0.72 (build 73)** at `build/Music Library 0.72.app`; schema **17**. No UI, packaging/version, SQL or recovery-installation change was needed. No native app, personal catalogue/preferences, source media or NAS destination was opened. New integration tests use unique temporary SQLite databases and seeded catalogue records only.

LibraryStore now owns an internal CatalogueAdmission. `withCatalogueUse` acquires or validates an explicit context before capturing the database, then awaits resource work. Public reload/search retain ownership through reads and cache publication; private context-taking helpers avoid reacquiring admission when nested work must finish during draining. `updateAlbum` owns its commit, reload and active-query reapplication as one scope. Public discs/tracks readers also capture their database inside the helper. These are the five migrated public methods. Missing-database behavior for an unstarted reload/search remains quiet; scoped resource use still throws for an absent database. Rejected search admission reports locally without adopting that query; existing search/reload generations and cancellation guards remain intact.

Read [CATALOGUE_USE_MIGRATION.md](CATALOGUE_USE_MIGRATION.md) for the complete declaration checklist: 125 public declarations/118 names in LibraryStore.swift, including overloads and Debug helpers, partitioned into scoped methods, remaining mutations/lifecycles, readers/previews, queued services and non-borrowing boundaries. The separate Debug navigation extension is also accounted for. Private callbacks/workers still require explicit lifecycle review. A final reload from an unscoped mutation does not retroactively cover its earlier database/artwork use.

New LibraryStoreAdmissionTests use a controlled query suspension to prove an admitted album edit finishes nested reload/search before a synthetic maintenance owner enters, new migrated methods refuse before SQL changes, a rejected query is not retained, and cancelled searches keep ownership until their held work drains without publishing stale results. They also cover provider/validation failure cleanup, post-drain reads, unstarted state and foreign/expired context refusal before database capture. Existing search-overlap and RA1 tests remain passing. No production caller requests exclusive maintenance; test reservations are internal fixture actions, not a claim that live restore/reset is now protected.

Validation passed: focused **18 tests/3 suites**; full Debug **263/55**, Release **252/52**, `swift build`, whitespace and added Markdown link checks. Logs `/private/tmp/musiclibrary-ra2-foundation-{focused,debug,release,build}.log`. Existing AVMetadataItem deprecation and a Debug synthetic-activity unstructured-task warning remain unrelated to this slice. No app artifact was requested for this backend migration.

Next: **RA2 non-provider album/detail CRUD (disc/track/alias/credit operations) and associated direct-reader migration**, retaining one context through each operation's refresh. Keep provider/artwork preparation, background scans/metadata/fingerprints, root health and queued capture/install as explicitly unaccounted follow-up lifetimes. Do not enable production maintenance reservation until all affected holders and nested paths are migrated and tested. Preserve transfer queue → admission order and avoid public ordinary reload from a future exclusive owner. Installation epochs/coherent archive capture remain RA3/RA4; source-audited recovery races and FR2 writes remain open/deferred. Full keyboard/VoiceOver, NAS/remount/device and other R8 acceptance stay open. Existing GitHub delivery authorization applies; inspect Git history/status for delivery state.

## Previous resume — RA1 isolated catalogue admission coordinator

This is a **backend primitive checkpoint**. Latest runnable artifact remains **Music Library 0.72 (build 73)** at `build/Music Library 0.72.app`; schema **17**. No UI, package/version, SQLite or LibraryStore behavior changed. No native app, personal catalogue/preferences, media or NAS destination was opened. New tests use only in-memory coordination and controlled continuations; existing full suites retain their disposable-fixture boundaries.

New internal main-actor `CatalogueAdmission` scopes ordinary resource use and FIFO maintenance. New operations fail locally once maintenance is queued; admitted operations drain before an exclusive context is granted. Release grants the next maintenance owner synchronously, leaving no ordinary-admission gap. Cancelled waiters are removed without cancelling earlier owners or reopening admission in front of a queued successor. A cancellation racing with grant is checked before entering the body. Running cancellation never revokes ownership early: the body and any awaited worker must drain before scope exit. The body owns safe cancellation/rollback policy; there is no automatic post-body cancellation error after successful work.

Contexts identify coordinator ownership and current membership. Explicit context reuse supports nested helpers even while admission is draining, without adding another ordinary count; tokens become invalid at scope exit and refuse cross-coordinator use. There is no TaskLocal bypass and no catalogue installation epoch yet. An exclusive owner can mark review required, refusing queued/new work while retaining its own cleanup context until return. The primitive has no automatic review-clear path. These contracts do not prevent a caller from incorrectly leaking raw resources or awaiting maintenance while holding a lease; integration must follow the documented lifetime/acquisition rules.

`CatalogueAdmissionTests` covers shared draining, FIFO with a cancelled middle waiter, cancelled sole/head reservations, repeated cancellation/grant races, pre-cancelled requests, actual detached-worker ownership after parent cancellation, body failures, nested/expired/foreign contexts and review-required cleanup/refusal. Tests use continuation gates, bounded condition waits and a suite time limit rather than guessed sleeps. Initial compilation required discarding Swift Testing Issue return values in diagnostic closures; no production defect was exposed.

Required checks passed: Debug **259 tests/54 suites**, Release **248/51**, `swift build` and whitespace checks. Logs `/private/tmp/musiclibrary-ra1-{focused,debug,release,build}.log`; the final full suites include all **9 lifecycle tests**, including the strengthened detached-worker case. Final review moved reservation registration before any await, independently of continuation-helper executor behavior; required checks were rerun for that source. Existing AVMetadataItem deprecation remains. No app packaging is needed for this unintegrated backend slice.

Next: **RA2 LibraryStore catalogue-use inventory and explicit context-taking helper foundation, then a first ordinary read/edit vertical slice with temporary-fixture coverage**. Keep production recovery reservation disabled until readers, nested helpers, background scans/metadata/fingerprints and managed-artwork holders are migrated and tested. Preserve transfer-queue → catalogue-admission order; never wait on maintenance from a held ordinary lease. The source-audited race gaps remain open despite passing RA1 tests. RA3 recovery/capture/epoch integration and RA4 archive/connection defense follow; FR2 remains deferred. Full keyboard/VoiceOver, NAS/remount/device and other R8 acceptance stay open. Existing GitHub delivery authorization applies; inspect Git history/status for the checkpoint.

## Previous resume — R8 recovery writer-admission audit

This is a **source-audit/documentation checkpoint**. Latest runnable artifact remains **Music Library 0.72 (build 73)** at `build/Music Library 0.72.app`; schema **17**. No production source, test implementation, package/version or catalogue changed. No native app, personal catalogue/preferences, media or NAS destination was opened. Existing automated tests used temporary recovery fixtures only.

Read [RECOVERY_WRITER_ADMISSION_AUDIT.md](RECOVERY_WRITER_ADMISSION_AUDIT.md) before implementing the next slice. LibraryTransferQueue orders participating backup/sharing/recovery services, but ordinary LibraryStore edits, root/access updates, managed-artwork operations, metadata/fingerprint workers and detached scans bypass it. Many operations capture a database actor across awaits; scans explicitly retain it. `database = nil` stops new captures during installation but does not drain or revoke existing holders. Scan cancellation only requests cancellation and does not wait for worker/finalization completion. Readers also matter because they can retain the old actor and publish stale state.

CompleteCatalogueArchive.create separately reads revision, copies SQLite, queries live artwork paths and copies managed files. The SQLite backup has its own consistency/integrity protections; the missing contract is coherence across all resources. Reset/cleanup create recovery before later mutations, leaving a source-visible snapshot-to-mutation window for unrelated writes. Potential omitted edits, stale actor writes, archive metadata/artwork mismatches and late cache publication are inferred race consequences, not reproduced corruption. Existing rollback, verified recovery, exact RESET confirmation and root/source preservation safeguards remain in place.

The audit includes an operation inventory, precise source links, proposed admission/epoch rules and twelve deterministic regression scenarios. Proposed order: RA1 isolated coordinator; RA2 scoped database/artwork-use migration including workers/readers; RA3 recovery/capture integration and epochs; RA4 coherent archive metadata/connection-close defense and native feedback. Acquisition order must avoid transfer-queue/admission deadlocks. New ordinary work should refuse once draining starts, while admitted users finish safely; never silently replay old edits against a replacement catalogue. Explicit FLAC writes keep separate backup/journal protections and must not be automatically undone.

Validation: `swift test --filter 'RecoveryTransferCoordinationTests|RecoveryTransferIntegrationTests|LibraryTransferQueueTests'` passed **19 tests/3 suites**. Log `/private/tmp/musiclibrary-recovery-admission-audit.log`. Source review, local Markdown target checks and `git diff --check` cover this documentation-only slice. Full Debug/Release suites and packaging were not rerun; preceding 0.72 results below remain historical evidence, not new concurrency coverage. No tests asserting unsafe behavior were added.

Next: **RA1 isolated catalogue admission coordinator and focused lease/drain/fairness/cancelled-waiter tests**. Keep it independent of LibraryStore/filesystem replacement initially; a passing primitive does not fix unintegrated call sites. Do not claim global protection until the planned migration and interleaving coverage are complete. FR2 path writes/relinking remain deferred. Full keyboard traversal with explicit keyboard-access configuration, spoken VoiceOver, NAS/remount/device and other R8 acceptance stay open. Existing GitHub push authorization applies; inspect Git history/status for delivery state.

## Previous resume — FR1 contextual accessibility (0.72)

Current artifact: **Music Library 0.72 (build 73)** at `build/Music Library 0.72.app`, Release/native architecture; schema **17**. This slice improves recovery-result accessibility without changing verification, persistence or root associations. Native checks used isolated synthetic fixtures only; no personal catalogue/preferences, media or NAS destination was opened. No system keyboard preference was changed.

FolderRecoveryPreview now exposes the sheet title, Verification results and file paths as headings. Each per-file hash disclosure has a contextual accessibility label containing the outcome and relative path, plus a unique path-specific identifier. Visible labels remain concise. Expected SHA-256 labels identify their reference index; computed SHA-256 and absent-hash messages remain available. A single asset reference uses singular wording. The Debug fixture displays NSApp.isFullKeyboardAccessEnabled to make the host's keyboard test mode explicit; this diagnostic does not change preferences and is excluded from Release.

Native QA caught an initial SwiftUI label-propagation problem: an accessibilityLabel on the entire DisclosureGroup replaced its expanded child text with repeated context. The final implementation applies the label/identifier to its title Text only. Rebuilt native checks independently targeted unverified and conflicting-file disclosures without ambiguity and confirmed one-reference/no-baseline text, two distinct expected hashes, and no-computed-hash messages were preserved. Headings were present in the AX tree and light-mode layout remained readable. Return began verification and Escape dismissed the sheet. These are AX/visual checks, not spoken VoiceOver acceptance.

Tab, Shift-Tab and an alternate Tab attempt did not establish focus traversal on this host. The Debug diagnostic explicitly reported full keyboard access **off**. Full keyboard-only traversal/disclosure activation therefore remains unverified until run in an explicitly configured test environment. Do not interpret this as passing all keyboard acceptance, or silently change the user's global settings to remove the limitation. Prior dark-mode and disposable real-file/picker evidence remains recorded below and was not rerun for this presentation-only slice.

Final source checks passed: `swift test` **250 tests/53 suites**, `swift test -c release` **239/50**, `swift build` and `git diff --check`. Logs `/private/tmp/musiclibrary-fr1-accessibility-{debug,release,build,native,package}.log`. Afterward the Debug-only keyboard diagnostic compiled and was inspected natively. No label-mirroring unit tests were added for this presentation change; existing verifier/session safety coverage remains unchanged. Existing AVMetadataItem deprecation remains. Scripts/package-mac-app.sh succeeded; the bundle reports version 0.72/build 73. Plist lint and strict deep codesign verification passed.

Next independent slice: **R8 recovery writer-admission audit** across scans/catalogue edits versus archive installation/reset, using source review and disposable-fixture regression design before proposing broader exclusion changes. Current service transfer serialization is not a global catalogue lock. Keep this an audit boundary; FR2 association writes/relinking remain deferred. Full keyboard traversal, spoken VoiceOver, NAS/remount/device acceptance and other R8 limits stay open. Existing GitHub delivery authorization applies; inspect Git history/status for the checkpoint.

## Previous resume — FR1 disposable real-file/picker acceptance

This is an **isolated integration fixture/acceptance checkpoint**. Latest production artifact remains **Music Library 0.71 (build 72)** at `build/Music Library 0.71.app`; schema **17**. No production package/version was needed. The ephemeral Debug fixture uses temporary SQLite and known synthetic bytes only. No personal catalogue/preferences, media or NAS destination was opened.

New FolderRecoveryFileFixture seeds five catalogue asset references using MusicDatabase's import APIs, without a scanner or metadata extractor. Initial seeding exposed the existing guard refusing confirmation for an offline root; the fixture now seeds first and marks its own original root offline afterward, preserving the production safeguard. The original directory deliberately does not exist. Candidate bytes provide matching, different and no-baseline cases; one referenced path is absent and one symlink points to a known sentinel outside the candidate but inside the disposable directory. Expected hashes are controlled fixture baselines, not learned from user replacements.

`Scripts/run-navigation-fixture.sh --folder-recovery-files-fixture` opens FolderRecoveryFileFixtureWorkspace, injects a real session into the production preview and keeps the native picker enabled. Session loading uses LibraryStore/MusicDatabase, permission uses the production security-scope factory, and hashing uses FolderRecoveryVerifier. An extra fixture-only guard permits exactly its candidate directory, allowing /var versus /private/var canonicalization; parents, unrelated file URLs and non-file URLs are refused. The dedicated bundle guard and Release flag refusal keep this out of normal startup. New files and injection controls are Debug-only; no permission substitute or generated report is used here.

Focused checks passed **5 tests/2 suites**. New tests verify the real five-outcome report, expected/read hashes where applicable, unchanged manifest, byte sentinels and symlink destination, absent original/missing paths, and bundle/URL boundaries. Required checks passed: `swift test` **250 tests/53 suites**, `swift test -c release` **239/50**, `swift build` and `git diff --check`. Logs `/private/tmp/musiclibrary-fr1-real-files-{focused,debug,release,build,native}.log`; existing AVMetadataItem deprecation remains.

Native light-mode acceptance passed choosing only the displayed temporary candidate, inert selection, explicit Verify and Verify Again, all five outcome groups, matching expected/read SHA-256 display, and symlink-refusal wording. After closing, Check Fixture Integrity reported unchanged manifest/revision/bookmark/status, candidate bytes, outside sentinel and link destination, with original/missing paths still absent. The integrity helper deliberately reads its own known sentinels for comparison; the verifier does not follow the symlink. This establishes local disposable picker/scope/read integration, not NAS/remount, sandbox endurance, or personal-media acceptance.

Next: **FR1 accessible result navigation and keyboard acceptance**, including unique contextual labels for each per-file hash disclosure (repeated generic labels were ambiguous to native automation in earlier checks). Keep full spoken VoiceOver, NAS/remount/device acceptance and other R8 limits open. No FR2 association writes, relinking or automatic scans are included. Existing GitHub push authorization continues; inspect Git status/history for checkpoint delivery state.

## Previous resume — FR1 synthetic mixed-result and cancellation acceptance

This is an **isolated fixture/acceptance checkpoint**. Latest production artifact remains **Music Library 0.71 (build 72)** at `build/Music Library 0.71.app`; schema **17**. No new production package/version is needed. The ephemeral Debug fixture runs the current preview/session with simulated reports. No personal catalogue/preferences, media or NAS destination was opened, and this fixture does not open any SQLite catalogue or read candidate files.

New Debug-only FolderRecoveryPreviewFixture creates two temporary candidate directories, eight generated outcome groups and ten asset references, including repeated CUE links and contradictory expected hashes. Its factory requires the dedicated navigation-fixture bundle ID, and its internal lease factory accepts only its two temporary children. Modes cover mixed results, changed catalogue, unavailable recheck, worker failure and manually paused progress. The pause deliberately ignores cancellation until released, modelling a blocked operation without making a filesystem/NAS call. Start/release/peak counters expose balanced scope ownership; these are simulated leases, not OS grants.

FolderRecoveryFixtureWorkspace opens through `Scripts/run-navigation-fixture.sh --folder-recovery-fixture --dark-appearance-fixture`. It bypasses LibraryStore startup, injects the existing production preview and disables its real folder picker. Synthetic scenario/candidate/progress/release controls are conspicuous and Debug-only. Close/Escape cancels and releases the synthetic pause; reopening resets selection. LibraryLaunchMode recognizes the new flag and refuses it in Release rather than entering normal startup. Normal production behavior remains unchanged.

Focused checks passed **5 tests/2 suites**. New fixture tests cover bundle/URL boundaries, every generated report mode, missing/error rechecks, failure/retry, CUE grouping, unchanged candidate contents, cancellation drain, superseding selection and disposal. Required checks passed: `swift test` **248 tests/52 suites**, `swift test -c release` **239/50**, `swift build` and `git diff --check`. Logs `/private/tmp/musiclibrary-fr1-fixture-{focused,debug,release,build,native}.log`. Existing AVMetadataItem deprecation remains.

Compact dark native acceptance passed all outcome-group availability, long-path expansion, missing-baseline details, changed/unavailable historical guidance, worker failure and retry admission, visible progress/cancel, disabled Verify while stopping, B superseding A before release, no stale result afterward, and balanced starts/releases with peak one. Return began verification; Escape dismissed and reopening showed released access and empty selection. Native menu selections needed their own state observation before Verify; a batched click initially ran the previous mode, then the observed mode verified correctly. This is automation sequencing, not a product failure. Mixed-result light mode, full keyboard traversal and spoken VoiceOver remain unverified.

Next: **FR1 disposable real-file/picker integration fixture using the production verifier**, with temporary seeded catalogue references and synthetic bytes only. Distinguish generated presentation evidence from real hashing and permission grants. Keep NAS/remount/device acceptance, broader accessibility and other R8 limits open. No FR2 association writes, relinking or automatic scan belongs in this next slice. Existing GitHub delivery authorization applies; inspect Git history/status for checkpoint delivery state.

## Previous resume — FR1 replacement-folder preview UI (0.71)

Current artifact: **Music Library 0.71 (build 72)** at `build/Music Library 0.71.app`, Release/native architecture; schema **17**. This slice adds the read-only replacement-folder preview. No personal catalogue/preferences, real media or NAS destination was opened during validation. The native walkthrough used the existing isolated navigation fixture and its empty temporary directory only. The production bundle is packaged without launching the personal catalogue.

In Settings → Music Folders, unavailable roots now offer **Review Replacement Folder…** beside their access guidance. New `FolderRecoveryPreview.swift` owns a FolderRecoveryPreviewSession and shows the original folder name/path and known volume metadata, then a candidate chooser. Selection is inert; explicit Verify References starts the check. The footer keeps Close, Verify/Verify Again and Cancel Verification available independently of scroll position. Cancelling explains that blocked NAS calls may need time to drain. Dismissal cancels the session; it does not persist a replacement bookmark or change root associations/status.

Results group all verifier outcomes with counts and expandable paths, hash evidence and reference counts. Missing baseline hashes remain unverified. Changed or unavailable catalogue rechecks retain historical guidance; unchanged means equal at completion only. Empty manifests show no references rather than a folder match. Comparison details show resolved path and captured revision. No Apply, automatic scan, relink, missing-asset mutation, source move or tag operation is introduced.

Validation: `swift build`, `swift test` **246 tests/51 suites**, and `swift test -c release` **239/50** passed. Logs `/private/tmp/musiclibrary-fr1-ui-{build,debug,release}.log`. Existing AVMetadataItem deprecation remains. The compact light-mode native walkthrough passed entry visibility, long registered-path wrapping, disabled Verify before selection, chooser cancellation without an error, inert selection of the temporary empty folder, successful explicit verification, no-references wording, expandable comparison details, scrolling and close with the original root still permission-required. This verifies a temporary-folder picker grant for the empty case, not nonempty real media or NAS permission/remount behavior. No new mirror-of-label tests were added for presentation-only code; existing session/backend regressions cover its safety mechanics.

Scripts/package-mac-app.sh succeeded; the bundle reports version 0.71/build 72. `plutil -lint`, strict deep `codesign` verification and `git diff --check` passed. BUILD_PLAN, IMPLEMENTATION_SPEC, FOLDER_RECOVERY_PLAN and MAC_AND_NAS_TESTING describe the new boundary and manual checks.

Next: **FR1 synthetic mixed-outcome and slow-progress/cancellation UI fixtures**, then native acceptance of grouped nonempty evidence, retry, superseding selection and stale catalogue messages. Repeat compact dark mode and keyboard checks; full VoiceOver, NAS/remount/device acceptance and other R8 limits remain open. Keep fixtures isolated from normal startup and the personal catalogue. Do not advance into FR2 association writes or claim full FR1/R8 acceptance from the empty native case. Existing GitHub push authorization continues; use Git status/history for checkpoint delivery state.

## Previous resume — FR1 permission-scoped preview orchestration

This is a **backend orchestration checkpoint**. Latest delivered app remains **Music Library 0.70 (build 71)** at `build/Music Library 0.70.app`; schema **17**. No UI, version metadata or packaged artifact changes were needed. No native app, personal catalogue/preferences, real media or NAS destination was opened. All tests use disposable databases and synthetic files; catalogue fingerprint changes in the freshness test are deliberate fixture actions.

New `FolderRecoveryPreviewSession` provides main-actor observable state for a future replacement-folder preview. Selecting a URL is inert. Explicit Verify captures the current root manifest, acquires security-scoped access and runs the existing read-only verifier. Access ends on success, failure or cancellation only after the worker drains. An admission latch prevents duplicate runs, including synchronous phase observers; cancellation or a new selection cannot start overlapping access. Selection/run identities discard late progress and results. A newest-only stream bounds pending progress updates. Session disposal cancels work without retaining the session across worker waits.

Completion re-reads the full manifest through LibraryStore and compares root metadata, revision and references including hashes. This catches fingerprint changes that do not increment revision. Results distinguish unchanged-at-recheck, changed and unavailable recheck; changed/unavailable results retain the captured historical evidence. No later freshness guarantee or global catalogue lock is claimed. No bookmark is persisted, root association/status changed, scan started or source file modified.

New `FolderRecoveryPreviewSessionTests` covers inert selection, permission refusal, balanced scope release, failure/retry, cancellation draining, superseded selections, late progress, duplicate admission, disposal and initial/final manifest failures. An integration test uses real temporary SQLite and the verifier, checks hash-only staleness, unchanged root records/revision and unchanged source bytes. Permission substitution is internal and restricted to disposable temporary child paths; these tests do not establish real OS grants.

Required checks passed: `swift test` **246 tests/51 suites**, `swift test -c release` **239/50**, `swift build`. Logs: `/private/tmp/musiclibrary-fr1-session-{debug,release,build}.log`. After test-only warning cleanup, all **8 focused session tests** passed again in both configurations. `git diff --check` also passed. Existing AVMetadataItem deprecation remains.

Next: **FR1 replacement-folder selection/progress/results UI**, using this session. Cancel on dismissal; show historical freshness and local retry/errors, preserve the original registered folder context, and keep Apply absent. A new Verify is needed for later catalogue changes. Actual picker/security-scope grants, remount/NAS/device acceptance, keyboard/VoiceOver and other R8 limits remain open. Cancellation cannot forcibly interrupt blocked filesystem calls. FR2 association writes remain deferred. Session GitHub push authorization remains applicable; inspect Git status/history for the delivered checkpoint.

## Previous resume — FR1 cancellable candidate verifier backend

This is a **backend verification checkpoint**. Latest delivered app remains **Music Library 0.70 (build 71)** at `build/Music Library 0.70.app`; schema **17**. No replacement UI, version metadata or app artifact changes were made. No native app, personal catalogue/preferences, real media or NAS destination was opened. Tests read/write only their disposable fixture directories; mutations used to test races are deliberate fixture actions, not verifier writes.

New FolderRecoveryVerifier accepts an immutable reference plan and an explicitly supplied accessible candidate URL. It runs on a detached worker, propagates parent cancellation and returns Sendable progress/evidence with the original manifest and all reference links. Only preflight-ready groups are opened; unverified, conflicting and syntactically unsafe groups produce evidence without file reads. Empty plans produce no verified-file evidence. Stable full hashes classify verified versus different content; missing/unreadable/unsafe/unstable paths carry local details, without bookmark or database writes.

The worker canonicalizes the root with realpath before strict no-symlink opening, anchors relative opens to its directory descriptor and rejects every referenced symlink, including in-root links. Files must be regular; nonblocking opens avoid FIFO waits. SHA-256 reads use bounded 256 KiB chunks and cancellation checks. Device/inode, size, mtime/ctime and a fresh anchored path walk must remain consistent. Root replacement invalidates the entire report. Descriptor lifetimes are explicitly retained around reads/traversal and closed on all exits.

Initial tests exposed Foundation preserving /var after symlink resolution, causing the strict root open to fail. Using filesystem realpath fixes that alias without loosening open flags. Focused tests cover stable/empty hashes, CUE grouping/read-once counts, missing/non-regular paths, symlink rejection, directory substitution, in-place mutation, atomic replacement, root replacement and parent/pre-start cancellation. A main-actor caller test confirms progress executes off-main. Final coverage includes nested directories and missing/non-directory parents.

Full required checks passed: Debug **238 tests/50 suites**, Release **231/49**, incremental build and whitespace check. After adding nested-path fixture coverage, the **7 focused verifier tests passed again in both Debug and Release**. Logs `/private/tmp/musiclibrary-fr1-verifier-*.log`. No native picker or OS permission grant is claimed.

The caller still owns security-scoped access. Cancellation is cooperative between chunks/metadata operations, not forced interruption of a blocked NAS syscall. Reports are historical per-file evidence, not an atomic filesystem snapshot. Catalogue staleness must compare a fresh manifest including hashes, not revision alone, because fingerprint recording does not increment revision.

Next: **permission-scoped preview orchestration and stale-result handling**, then replacement selection/progress UI. No Apply/path-writing service is included; FR2 remains deferred. Actual permission/remount/NAS/device acceptance and the other recorded R8 limits remain open. Full FR1 UI and R8 are not complete. Session GitHub delivery authorization remains applicable; inspect Git status/history for checkpoint delivery state.

## Previous resume — FR1 read-only manifest and preflight foundation

This is a **backend foundation checkpoint**. Latest delivered app remains **Music Library 0.70 (build 71)** at `build/Music Library 0.70.app`; schema **17**. No user-facing UI, version metadata or app artifact changes are needed. No native app, candidate directory, personal catalogue/preferences, media or NAS destination was opened. All validation uses temporary databases and synthetic references, with no candidate-file reads.

MusicDatabase.folderRecoveryManifest(rootID:) now captures one root's metadata, catalogue revision and every digital-asset reference in a deferred read transaction. It returns only a SHA-256 bookmark digest, never bookmark bytes. References retain asset IDs, track IDs, exact relative paths, expected hashes and CUE start/end ranges. Other roots and unconfirmed import candidates are not included. Unknown roots fail cleanly and release the read transaction; repeated snapshots do not change revision or root access status. LibraryStore exposes this read-only use case without invoking access refresh, scanning or migration.

New domain snapshot/reference/manifest types are immutable, Equatable and Sendable, without a client/export encoding route. FolderRecoveryReferencePlan groups identical relative-path strings, preserving every reference. This is not proof that aliases or symlinks name one physical file. Groups are ready-to-verify only when every reference has the same valid full SHA-256 value; missing/malformed values remain unverified, contradictory hashes conflict, and unsafe/ambiguous path syntax is rejected. Hex case is normalized for comparison, not persisted. No verified/missing/unreadable file verdict is produced because no file has been opened. Empty groups do not establish a verified empty root.

Focused coverage passed **6 tests/2 suites**, including 11 parameterized unsafe-path cases. Persistence coverage uses real synthetic CUE references for two roots, checks isolation/bookmark digest/track and range preservation, unchanged root records/revision and transaction cleanup. Application coverage checks grouping, incomplete/conflicting evidence and no access refresh. Final required checks passed: Debug **231 tests/49 suites**, Release **224/48**, incremental build and whitespace check. Logs `/private/tmp/musiclibrary-fr1-manifest-*.log`.

Changed files: FolderRecoveryManifest domain models, MusicDatabase query, LibraryStore use case, FolderRecoveryReferencePlan and their application/persistence tests. BUILD_PLAN, IMPLEMENTATION_SPEC and FOLDER_RECOVERY_PLAN distinguish this foundation from remaining FR1 work.

Next: **cancellable candidate-file verifier**, with containment/symlink protection, stable-file checks, off-main chunked hashing and temporary fixture coverage. Replacement selection/progress UI follows the verifier. No Apply control or path-writing service is authorized by a verified preview; FR2 remains deferred. Actual OS permission renewal, remount/device/NAS acceptance, global catalogue exclusion, keyboard/VoiceOver and other R8 limits remain open.

Delivery: the preceding accumulated changes were pushed as 9474c6b. The user's GitHub push authorization and established origin/main destination remain in session; inspect Git status/history for this checkpoint's resulting delivery state.

## Previous resume — R8 moved-folder recovery design

This is a **documentation/design checkpoint**. Latest runnable artifact remains **Music Library 0.70 (build 71)** at `build/Music Library 0.70.app`; schema **17**. No source implementation, version metadata, app artifact or catalogue changed this slice. No native app, permission picker, personal catalogue/preferences, media or NAS destination was opened. Existing uncommitted implementation from earlier checkpoints was preserved.

Read the new [FOLDER_RECOVERY_PLAN.md](FOLDER_RECOVERY_PLAN.md) before continuing folder recovery. BUILD_PLAN's File identity and relocation section links to it. It distinguishes existing same-path Renew Access, existing OS bookmark resolution that can find the original directory after a move, and a future manually selected replacement. A volume identifier is not directory/content identity, and optional stored hashes mean a same-looking replacement cannot safely be treated as verified.

The concrete next implementation slice is **FR1: read-only replacement-folder preview**. Add a root-scoped immutable reference manifest with expected hashes and captured state; explicitly verify referenced files beneath the selected directory off the main actor. Group repeated physical paths while preserving all asset IDs. Show verified/different/unverified/missing/unreadable/unsafe/conflicting evidence, progress and cancellation. Reject escaping paths/symlinks before file reads and detect candidate changes while hashing. No Apply control, persisted replacement bookmark, root status/path update, missing-asset mutation or automatic scan belongs in FR1. Existing hashing lacks the newly required cancellation/stability checks; do not claim those already exist.

The plan also documents a deferred FR2 write contract: explicit review, strong current evidence for every reference, verified local complete recovery archive, revalidation and atomic expected-state root metadata update preserving all IDs/relative paths/relationships. Writer exclusion must be resolved first because the current transfer queue does not serialize all scans/edits. No automatic relinking or source-file operation is introduced by the design. Missing baseline hashes cannot be manufactured from the replacement itself.

Validation this slice: source audit against StorageRoot, LibraryStore access resolution/renewal, SQLite reference/hash queries and AssetFingerprinting; local Markdown target and whitespace checks. No builds/tests were rerun for documentation-only changes. Prior 0.70 tests/artifact evidence remains recorded below, not newly re-established here. Successful macOS permission renewal with a disposable authorized folder remains unverified; cancellation and opaque persistence tests do not establish a grant.

Next: **FR1 root-scoped manifest/model and read-only verifier foundation**, with temporary fixtures and no path-writing service. Keep FR2, actual permission/remount acceptance, device/NAS, full keyboard/VoiceOver, crash/restart and other R8 limits open. Full R8 is incomplete.

Delivery authorization: the user explicitly requested GitHub push on 10 November 2026. The accumulated verified implementation and this recovery design are being checkpointed to the established `origin/main` repository. Use Git status/history for the resulting local/remote commit state. Earlier approval-block notes below describe historical checkpoints, not a current prohibition.

## Previous resume — R8 same-folder permission renewal

Current slice: **Music Library 0.70 (build 71)**, schema **17**. Renew Access in a Music Folders row opens a folder picker and updates the existing root's permission bookmark. It preserves root ID/name/scope/path/volume and all relative asset references, without adding a root, relocating files, relinking assets or starting a scan. The expected registered path is selectable in unavailable-folder guidance. Progress, errors and success remain local to the row.

LibraryStore.renewStorageRootAccess fetches the current root, validates the selected file URL's standardized path before requesting access, requires selected-folder security scope and directory metadata, checks a known registered volume UUID, then creates a fresh bookmark. If the root has no stored volume identifier, validation is path-based; this does not prove physical media identity. Known mismatches or unverifiable expected volumes refuse. MusicDatabase.renewStorageRootBookmark performs an expected-path update in a transaction and increments revision only after one matching row changes. Missing/stale roots and empty bookmarks refuse without a write. No schema migration was needed.

New application tests cover same versus parent/child/other paths, known volume mismatch/absence, and service refusal before permission/write for wrong selection or missing root. Persistence tests import synthetic references first, revoke permission, then renew with opaque fixture bookmark bytes. They verify one root, original asset IDs/root-relative paths, scope/name/volume preservation, refreshed access flags, one revision increment and unchanged source sentinel bytes. Parameterized invalid-write cases preserve the old bookmark/status/revision. The initial test setup incorrectly attempted import after permission was revoked; correcting the fixture order retained the existing import guard rather than weakening it.

All automated data is temporary; opaque persistence bookmarks do not establish successful macOS permission grants. No personal catalogue/preferences, source media or NAS destination was opened/changed. Compact light native inspection confirmed Renew Access and the wrapped expected-path guidance. The native folder picker opened; Cancel returned to the same permission-required root without a success/error message or scan. No folder was selected or permission granted. The fixture was quit and confirmed absent; no helper crash.

Focused validation passed **4 tests/2 suites**, including parameterized invalid writes. Final required suites passed: Debug **225 tests/47 suites**, Release **218/46**, plus incremental build and whitespace check. Release artifact `build/Music Library 0.70.app` passed plist lint, version 0.70/build 71 and strict deep signature verification. Logs `/private/tmp/musiclibrary-070-*.log`.

Changed implementation: StorageRootAccessRenewal validation helper, LibraryStore use case, MusicDatabase transaction, MusicFolderScanControls picker/feedback and new application/persistence tests. Next: **disposable authorized-folder renewal acceptance and moved-folder recovery design**, preserving identity and references. Same-path renewal deliberately refuses relocated folders. Actual OS grant/remount behavior, unknown-volume identity, global exclusion of unrelated catalogue operations, full keyboard/VoiceOver, device/NAS and other R8 limits remain open. Full R8 is incomplete.

Delivery state: this and preceding checkpoints remain local/uncommitted. Automatic approval review rejected commit/push to main pending specific user authorization, which has not arrived. Do not retry Git mutations as a workaround. The 0.70 app is available locally.

## Previous resume — R8 Music Folders scan controls

Current slice: **Music Library 0.69 (build 70)**, schema **17**. New MusicFolderScanControls extracts per-folder scope/scan controls from StorageRootList. Unscanned folders show Scan Folder and an explanation; existing batches show Rescan Folder, outcome/counts and Review Scan. Any known active scan for the root replaces the outcome with a spinner and available live counters. Review links select the active batch when present, otherwise the latest recorded batch, and remain usable offline.

The view owns row-local startup/access-check/error state. Startup clears the previous error, synchronously blocks another local submission and invokes the shell's existing Imports route after the service returns a batch ID. Visible Check Access uses the existing access-refresh service and reports failures locally. Scope failures also stay in the row. Startup/access checks and known active scans disable scan/scope controls appropriately; this does not globally serialize scans or other catalogue edits. Existing root headers and context actions are preserved.

Source services, SQL, root identifiers, scan admission and media safety behavior did not change. Unavailable guidance asks users to reconnect/restore permission then check access; it does not advise creating another root for existing assets. Explicit existing-root permission renewal is still an identified workflow gap. Debug registered-folder mode includes a clearly synthetic startup error control through the same helper; it requires the fixture bundle identity and flag and compiles out of Release. It runs no file/service operation.

Validation used only temporary navigation fixtures. In the compact light registered-folder fixture, native checks confirmed disabled Scan Folder, Not scanned yet, visible Check Access and permission guidance. The synthetic startup failure appeared locally; Check Access cleared it while retaining permission-required state, without a global alert. In the import-review fixture, native checks confirmed Rescan Folder, Completed / 4 audio files / 0 errors and Review Scan. That action opened the recorded batch's Import Review while the root was unavailable; no approval/matching/scan action ran. Both fixtures were quit and confirmed absent, with no helper crash. Live scan counters and successful startup were source-reviewed, not exercised natively.

Required checks passed: Debug **221 tests/45 suites**, Release **214/44**, incremental build and whitespace check. Release artifact `build/Music Library 0.69.app` passed plist lint, version 0.69/build 70 and strict deep signature verification. Logs `/private/tmp/musiclibrary-069-*.log`. No new domain tests were added for this presentation/routing slice; existing suites cover service admission and fixture isolation. No personal catalogue/preferences, media or NAS destination was opened/changed, and no actual permission grant/registration occurred.

Changed files: new MusicFolderScanControls, shell composition, version metadata and relevant build/spec/testing documents. Next: **existing-root permission renewal workflow audit**, preserving the root ID and all relative asset references. Do not substitute duplicate root creation or automatic relinking. Actual scan startup/progress, full keyboard/VoiceOver, multi-window/sheets, long queues, crash/restart recovery, unrelated scans/edits, R7 drag and real audio/NAS/iPad remain open. Full R8 is incomplete.

Delivery state: this and previous checkpoints remain local/uncommitted. Automatic approval review rejected commit/push to main pending specific user authorization, which has not arrived. Do not retry Git mutations as a workaround. The 0.69 app is available locally.

## Previous resume — R8 scan chooser guidance and local errors

Current slice: **Music Library 0.68 (build 69)**, schema **17**. ScanRootPicker is extracted into its own Mac view. It explains registered-folder versus album-subfolder scans and review before adding releases. Unavailable folders have Settings/access guidance; the subfolder chooser is disabled when no registered folder is available. Empty registration also explains where to add folders. Source services, SQL and permission/scan admission guards are unchanged.

The chooser now keeps startup/file-selection errors selectable inside its sheet rather than sending them to the global catalogue alert. One helper synchronously owns startup admission, clears prior failure on another attempt, blocks duplicate submission/dismissal while starting and invokes the existing callback before closing after admission. The Albums shell now supplies a callback opening Imports at the new batch. Album attachment retains its existing callback; its intended target is unchanged. Settings' direct Rescan controls remain separate and are the next bounded workflow audit.

Debug --registered-folder-fixture composes an empty temporary catalogue with a real empty temporary directory and deliberately stale available status, but no permission bookmark. The service rechecks access and refuses before creating a batch or scanning files. New regression verifies the root remains confined to the fixture, status becomes permissionRequired, albums/imports stay empty and no global error is published. The release launch-mode regression includes the new flag so it cannot open a personal catalogue. No production preference, launch argument or service path bypasses permission checks.

No personal catalogue/preferences, media or NAS destination was opened/changed. Native light checks found startup had already rechecked the missing bookmark, correctly disabling the root/subfolder action and showing Settings guidance. A follow-up Debug-only Show Synthetic Scan Error control (fixture bundle identity plus registered-folder flag required) throws through the same startup helper without service/file calls. Its selectable red error wrapped inside the chooser without overlap; Cancel returned to zero albums with no global alert. Both fixtures were quit and confirmed absent; no helper crash. Actual permission grants and successful scan startup were not performed.

Required full suites passed: Debug **221 tests/45 suites**, Release **214/44**, plus incremental build and whitespace check. After the final Debug-only presentation control, **10 focused navigation/launch tests** passed and the Debug fixture rebuilt for native checks. This control compiles out of Release; unchanged Release artifact `build/Music Library 0.68.app` passed plist lint, version 0.68/build 69 and strict deep signature verification. Logs `/private/tmp/musiclibrary-068-*.log`.

Changed files: new ScanRootPicker, shell route/extraction, LibraryNavigationFixture/LibraryLaunchMode, fixture/safety tests, version metadata and relevant plan/spec/testing documents. Next: **Music Folders first-scan labels, progress and review routing**. Successful admitted scan navigation is source-reviewed here, not proven through a real authorized-folder scan. Keep actual permission/scan/device acceptance, full keyboard/VoiceOver, multi-window/sheets, long queues, crash/restart recovery, unrelated scans/edits and R7 drag explicitly open. Full R8 is not complete.

Delivery state: changes remain local/uncommitted. Automatic approval review previously rejected commit/push to main pending specific user authorization, which has not arrived. Do not retry Git mutations as a workaround. The 0.68 app is available locally.

## Previous resume — R8 first-run library guidance

Current slice: **Music Library 0.67 (build 68)**, schema **17**. The empty album library now distinguishes physical and digital entry. Validation uses a temporary Debug navigation app; no personal catalogue/preferences, actual media or NAS destination was opened/changed. No folder permission, registration, scan or MusicBrainz request was executed during native checks.

New AlbumLibraryEmptyState extracts two starting cards with purpose, steps and source-file assurances. Add Physical Album opens the existing Find/Review/Your Copy workflow. Import Music Folder opens Music Folders setup when no root exists, or ScanRootPicker when roots already exist. The empty Settings folder view explains the Add Music Folder action, permission and later scan/review steps. That toolbar action now explicitly requests its text label alongside the icon. Filter/search no-results remain separate, with Clear Search and Filters rather than onboarding actions. No source service, SQL or scan admission behavior changed.

Debug navigation accepts --empty-library-fixture and composes a migrated empty temporary database before seed records are created. Its test verifies ready state with no albums, roots, imports or contributors. Launch-mode safety treats this flag as a fixture request, refusing it in Release instead of opening the personal catalogue. Default populated fixtures remain unchanged. An initial visual pass found an unavailable folder.badge.music symbol; the digital card now uses the supported folder symbol.

Initial compact light native checks confirmed both card descriptions, physical entry opening and Cancel returning without saving, digital entry opening Music Folders with permission/scan guidance, search showing No matching albums and clearing restoring the cards. Final compact dark checks confirmed the corrected folder icon, visible Add Music Folder toolbar text and setup route/guidance without visible overlap. Both fixtures were quit and confirmed absent from running inventory; no helper crash. Required final suites passed: Debug **220 tests/45 suites**, Release **214/44**, plus incremental build and whitespace check. Logs `/private/tmp/musiclibrary-067-*.log`. Release artifact `build/Music Library 0.67.app` passed plist lint, version 0.67/build 68 and strict deep signature verification.

Changed implementation: AlbumLibraryEmptyState, shell empty-state routing/folder guidance, LibraryNavigationFixture, LibraryLaunchMode and relevant fixture/safety tests. Next: **registered-folder first-import progression and task-local permission/scan feedback audit**, using temporary data. Actual permission grants and scan progression were not covered here. Full keyboard/VoiceOver, other window sizes, multi-window/sheets, long queues, crash/restart recovery, unrelated scans/edits, R7 drag and real audio/NAS/iPad remain open. Full R8 is not complete.

Delivery state: changes remain local/uncommitted. Automatic approval review rejected commit/push to main pending specific user authorization, which has not arrived. Do not retry Git mutations as a workaround. The 0.67 artifact is available locally.

## Previous resume — R8 partial rollback acceptance

This is a **recovery validation checkpoint**. Latest delivered app remains **Music Library 0.66 (build 67)** at `build/Music Library 0.66.app`; schema **17**. Only internal fault hooks/tests were added, so no new app package/version is needed. All checks use disposable temporary catalogues, archives, artwork and byte sentinels. No native app, personal catalogue/preferences, real recovery data, actual source audio or NAS destination was opened or changed.

The internal temporary initializer now accepts an optional failRecoveryRollbackAt boundary: afterDatabase or afterArtwork. A private check requires configured temporary composition, consumes the matching fault once and throws after the original has moved back, before catalogue reopening. Archive restore checks both boundaries; database-only restore checks the database boundary. Normal startup, preferences and launch arguments cannot configure these hooks. Existing rollback behavior required no further production correction.

Two new parameterized archive cases verify recovery after the database returns while original artwork remains in rollback storage, and after both originals return while the store has not reopened them. Both retain the checksum-verified complete recovery archive at the prior revision. Tests inspect the original title through a separate temporary database connection, verify the expected live/rollback artwork bytes, ensure consumed rollback files are absent, and check unchanged source bytes. The database-only case verifies its recovery URL points to the original now back at the catalogue path, rather than an absent Recovery file. Its artwork remains unchanged.

All three interruption scenarios retain both error details, review-required guidance and an idle queue; store edits and another restore are refused. The app does not infer successful recovery from file presence alone. Focused validation passed **15 recovery tests** including previous move/copy failure cases. Required full suites passed: Debug **219 tests/45 suites**, Release **214/44**, plus incremental build and whitespace check. Logs `/private/tmp/musiclibrary-rollback-interruption-*.log`. No process termination, actual permission/disk failure, native UI or restart/manual repair acceptance is claimed.

Changed files: LibraryStore internal fault composition, RecoveryTransferIntegrationTests, BUILD_PLAN, IMPLEMENTATION_SPEC and this handoff. Next: **R8 first-run empty-library workflow audit**, checking Add Physical Album and Import Music Folder guidance against implemented navigation before changing UI. Keep process termination/restart recovery, unrelated scan/edit coordination, full keyboard/VoiceOver, multi-window/sheets, long queues, R7 drag and real audio/NAS/iPad explicitly open. Full R8 remains incomplete.

Delivery state: this and earlier checkpoints remain local/uncommitted. Automatic approval review rejected commit/push to main pending specific user authorization; no explicit approval has arrived. Do not retry Git mutations as a workaround. The 0.66 app remains available locally.

## Previous resume — R8 original-file move recovery fix

Current slice: **Music Library 0.66 (build 67)**, schema **17**. Recovery tests use disposable temporary catalogues, archives, artwork and byte sentinels. No native app, personal catalogue/preferences, real recovery data, actual source audio or NAS destination was opened or changed.

New internal one-shot move faults reproduce failures before moving the original database, and before moving artwork after database displacement. All three initial cases failed: both restore paths treated missing rollback files as incomplete recovery even when originals had never moved. Archive recovery could also leave a displaced database unavailable beside untouched live artwork. Diagnostic log `/private/tmp/musiclibrary-move-failure-before.log` records the failing regression.

Archive installation now tracks successful database/artwork moves separately, off the main actor. Rollback validates each original at its expected location before removal, restores only moved originals and preserves unmoved artwork. If no artwork existed before installation, replacement artwork is still removed on recovery. Ambiguous/missing originals remain review-required rather than being guessed at. Database-only restore likewise reopens an intact unmoved original. Both paths report recovered only after reopening/migration/reload. Faults remain confined to the internal validated temporary composition; production initialization/preferences/launch flags cannot enable them.

Database-only restore now requires an available database before verification/replacement, preventing another direct service restore while recovery is unresolved. Its retained prior-database filename includes a UUID to avoid same-second collisions. Tests verify consecutive successful restores retain two independently valid prior databases; unresolved recovery refuses another restore without changing installed bytes or the review message.

The corrected focused recovery suite passed **13 tests**, including two archive move cases and database-only move failure, plus previous partial-copy and incomplete-recovery checks. Successful move-failure recovery preserves title/revision/artwork, source sentinel, idle queue and writable edit/retry. Final full suites passed: Debug **217 tests/45 suites**, Release **212/44**, plus incremental build and whitespace check. Release artifact `build/Music Library 0.66.app` passed plist lint, version 0.66/build 67 and strict deep signature verification. Logs `/private/tmp/musiclibrary-066-*.log` and `/private/tmp/musiclibrary-move-failure-debug.log`. No new native presentation check is needed for unchanged UI; prior 0.65 light/dark evidence remains applicable.

Next: **rollback failures after restoring some originals**, with temporary fault boundaries and retained recovery checks. Process termination/restart, unrelated scan/edit coordination, full keyboard/VoiceOver, multi-window/sheets, long queues, R7 drag and real audio/NAS/iPad remain open. Full R8 is not complete.

Delivery state: this and prior checkpoints remain local/uncommitted. Automatic approval review rejected commit/push to main pending specific user authorization, which has not arrived. Do not retry Git mutations as a workaround. The 0.66 app artifact is available locally.

## Previous resume — R8 partial artwork-copy failure acceptance

This is a **recovery validation checkpoint**. Latest delivered app remains **Music Library 0.65 (build 66)** at `build/Music Library 0.65.app`; schema **17**. The internal fixture/test extension does not consume another app version. No native app, personal catalogue/preferences, real recovery files, actual source audio or NAS destination was opened or changed this slice.

LibraryStore's internal temporary initializer now accepts default-false failRecoveryArtworkCopy. Its one-shot fixture root reaches the archive installer after the database copy finishes. The helper checks temporary source/destination boundaries and the first artwork file's regular-file/non-symlink status, writes the first 128 source bytes to the replacement artwork directory, then throws. Normal composition retains the existing complete-directory FileManager copy. Production initialization, preferences and launch arguments cannot enable this fault. Database-only restore does not copy artwork and is unaffected by this hook.

RecoveryTransferIntegrationTests adds two parameterized cases. Successful rollback restores the live title/revision, full original cover and live-only artwork, preserves the absence of an archived-only back cover, removes rollback staging and permits a writable edit followed by retry. Retry installs both archived artwork files and removes the prior live-only file. Failed rollback leaves the replacement database installed and only a truncated cover, while the prior verified database and full original artwork set remain in rollback storage. Review guidance is retained and edits are refused. Both cases verify the complete recovery archive at the prior revision, idle queue and unchanged temporary source-byte sentinel.

The first run rejected the fixture's nested artwork directory, which the archive contract does not support. The fixture was corrected to the existing flat layout; no archive scope was expanded. Corrected focused validation passed **11 recovery tests**, including both new artwork cases and all four database partial-copy cases. Required full suites passed: Debug **215 tests/45 suites**, Release **210/44**, plus incremental build and whitespace check. Logs `/private/tmp/musiclibrary-artwork-copy-*.log`. No native UI or real filesystem-permission failure acceptance is claimed.

Changed source is confined to LibraryStore's internal recovery fault composition and RecoveryTransferIntegrationTests, plus BUILD_PLAN/IMPLEMENTATION_SPEC/current handoff. Next: **failure while moving original database/artwork into rollback storage**, using disposable fixtures and preserving verified recovery/confirmation safeguards. Crash/restart recovery, unrelated scans/edits, full keyboard/VoiceOver, multi-window/sheets, long queues, R7 drag and real audio/NAS/iPad remain open. Full R8 is not complete.

Delivery state: this and the preceding local checkpoints remain uncommitted. Automatic approval review previously rejected commit/push to main pending specific user authorization; no explicit approval has arrived. Do not retry Git mutations as a workaround. The existing app artifact remains available locally.

## Previous resume — R8 partial database-copy failure acceptance

This is a **recovery validation checkpoint**. Latest delivered app remains **Music Library 0.65 (build 66)** at `build/Music Library 0.65.app`; schema **17**. No new app version is needed for the internal fault harness/tests. No native app, personal catalogue/preferences, actual recovery data, source audio or NAS destination was opened or changed this slice.

The remaining recovery matrix previously tested installation errors only after copying finished. LibraryStore's internal temporary initializer now accepts default-false failRecoveryDatabaseCopy. The one-shot flag supplies the validated fixture root to a shared database copy helper in both restore paths. Normal composition keeps FileManager.copyItem unchanged. Fault composition checks both source/destination remain inside the fixture root, writes the first 128 source bytes as a real truncated replacement and throws before database opening. Archive artwork copying has not started at this point. No production initializer, preference or launch argument enables the fault.

RecoveryTransferIntegrationTests adds four parameterized cases: complete-archive and database-only restore, each with successful or deliberately failed rollback. Successful recovery preserves the live title/revision/artwork, reopens a writable catalogue, releases the transfer queue and permits retry with the original source. Failed rollback leaves the replacement at 128 bytes, retains verified prior database payloads and original artwork, reports review-required state and refuses edits. Complete recovery archives are checksum-verified at the prior revision; byte sentinels confirm source media references were not modified. All files are disposable temporary data. The focused suite passed **10 tests**, including all four new cases. Required full suites passed: Debug **214 tests/45 suites**, Release **209/44**, plus incremental build and whitespace check.

Changed source: `Sources/MusicApplication/LibraryStore.swift` and `Tests/MusicApplicationTests/RecoveryTransferIntegrationTests.swift`. BUILD_PLAN/IMPLEMENTATION_SPEC record the bounded acceptance and remaining limits. Logs `/private/tmp/musiclibrary-partial-copy-*.log`. No new native walkthrough is claimed; the previous 0.65 light/dark presentation evidence remains applicable.

Next: **archive artwork-copy interruption acceptance**, using temporary fixtures and preserving verified recovery/confirmation safeguards. Still open: partial artwork copies, failures while moving original files, crash/restart recovery, unrelated scan/edit coordination, full Tab/VoiceOver, multi-window/sheets, long queues, R7 drag and real audio/NAS/iPad validation. Full R8 is not complete.

Delivery state: the preceding 0.65 changes and this checkpoint remain local/uncommitted. Automatic approval review rejected commit/push to main because specific user authorization was required; the user has not explicitly approved that action. Do not retry Git mutations as a workaround. Continue authorized local implementation; inspect status and obtain explicit approval before remote delivery.

## Previous resume — R8 recovery context across Settings

Current slice: **Music Library 0.65 (build 66)**, schema **17**. Production changes are limited to Settings presentation. Native checks launched separately identified temporary Debug navigation apps using synthetic recovery outcomes. No personal catalogue/preferences, real recovery data, source audio or NAS destination was accessed or changed.

Sharing and Advanced now show a Recovery Needs Review section whenever the session retains recoveryReviewMessage. It includes the selectable full error/path plus a short explanation that sharing, backup and maintenance actions are unavailable. The section sits outside disabled action controls; category navigation and keyboard shortcuts remain available. Backup & Restore keeps its existing guidance location without another banner. Legacy combined-category rendering also avoids a second banner. Advanced suppresses catalogueMaintenanceStatus only when it exactly equals the retained review message, preserving distinct maintenance details. No service guards, confirmation, queue, database or recovery behavior changed.

Compact dark and light native walkthroughs used Show Incomplete Outcome and Command-Option-5/7. Both categories displayed the full wrapped guidance/path without visible overlap, and affected action controls appeared disabled. The dark Backup & Restore check retained its once-only guidance. Show Recovered Outcome removed the new incomplete banners from both categories; Sharing remained unconfigured, so its normal destination guard still applied. Dark General remained revision 499 with 241 issues. Both fixtures were quit and confirmed absent from the running-app inventory. No chooser, restore, cleanup, reset or publication was invoked, and no automation-helper crash occurred.

The synthetic setter does not set maintenance status to the same recovery error. Exact-match maintenance deduplication was source-reviewed, not exercised by this native fixture; distinct maintenance text remained visible as intended. Text selection remains enabled in source; clipboard and spoken VoiceOver were not tested this slice.

Required checks passed: Debug **213 tests/45 suites**, Release **208/44**, incremental build and whitespace check. Existing recovery/service tests remain unchanged; no domain tests were added for this presentation-only change. Logs `/private/tmp/musiclibrary-065-*.log`. Release artifact `build/Music Library 0.65.app` passed plist lint, version 0.65/build 66 and strict deep signature verification.

Next: **audit remaining R8 acceptance gaps and select one bounded slice**, starting with temporary-fixture partial-copy failure coverage before expanding recovery behavior. Preserve full keyboard/VoiceOver, multi-window/sheets, long-queue, partial-copy/restart, R7 drag and real NAS/audio/iPad limitations. This checkpoint does not complete R8 or establish durable recovery after restart. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 native recovery-message validation and duplicate guidance fix

Current slice: **Music Library 0.64 (build 65)**, schema **17**. Native checks launched only separately identified temporary Debug navigation apps. Synthetic outcomes invoke no file/recovery operations and create nothing at the displayed synthetic recovery path. No personal catalogue/preferences, actual recovery data, source media or NAS destination was accessed/changed.

Debug `--recovery-message-fixture` adds Show Recovered Outcome/Show Incomplete Outcome controls in navigation mode. LibraryStore's Debug-only setter requires a non-background injected store without a live catalogue URL, builds a clearly synthetic RestoreRecoveryError and updates presentation-only state. A Debug onChange feeds the actual SettingsTransferTasks failure pipeline, including initial Settings category mount. Normal stores refuse these setters. New navigation regression verifies outcomes/review state and unchanged revision; fixture controls/state compile out of Release.

The initial compact light walkthrough showed correct successful-rollback wording and enabled retry/confirmation explanation, and disabled incomplete-recovery controls. It also exposed duplicate long incomplete guidance: both the stable review message and local restore feedback rendered the same error. Settings now suppresses local archive feedback only when it exactly matches the retained review message. Different failures remain visible; recovery checks and disabled-state logic are unchanged.

Fresh corrected compact fixtures passed in dark and light: incomplete guidance/path appeared once, wrapped inside the content area, archive export/retry controls were visibly disabled, and retry explanation was absent. Expanded dark database-only controls also appeared disabled. Recovered outcome retained its error detail and retry explanation; no chooser was opened. In corrected light mode, double-click selection of a recovery-path segment was confirmed by the AX selected-text result/highlight. Clipboard copying and spoken VoiceOver were not tested. Dark General returned revision 499/241 issues. All three fixture apps were quit and confirmed absent from running inventory; no helper crash.

Required final suites passed: Debug **213 tests/45 suites**, Release **208/44**, incremental build and whitespace check. Release `build/Music Library 0.64.app` passed plist lint, version 0.64/build 65 and strict deep signature verification. Logs `/private/tmp/musiclibrary-064-*.log` and initial `/private/tmp/musiclibrary-recovery-ui-*.log`. Existing service rollback/backup/reset tests remain applicable; native checks validate presentation, not another real restore.

Pending: incomplete recovery context while visiting Sharing/Advanced (controls are blocked but guidance is currently concentrated in Backup & Restore), full Tab/VoiceOver, multi-window/sheets, long queues, forced partial-copy/restart handling, R7 drag and actual NAS/audio/iPad acceptance. Full R8 is not claimed complete.

Next: **show consistent recovery-review context on other affected Settings categories**, avoiding duplicated guidance and keeping navigation available. Use the synthetic fixture for light/dark checks; do not invoke failures on personal data. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 recovery outcome/status reporting

Current slice: **Music Library 0.63 (build 64)**; schema **17**. Service tests use only temporary recovery fixtures; no native app, personal catalogue/preferences, source audio or NAS destination was opened/changed.

New RestoreRecoveryError distinguishes restoredPreviousCatalogue from recoveryIncomplete and carries the original restore failure, optional rollback failure and recovery URL. Both restore catch paths now check rollback file removal/moves and sidecar cleanup, reopen/migrate and reload the recovered catalogue before reporting that the previous catalogue was restored. Archive rollback requires expected prior database/artwork files before deleting replacement files. Database restore now catches failure while moving the current database as well as replacement errors. Preflight validation outside installation keeps its original error meaning.

Successful rollback still throws an error because the requested restore failed, but the message explicitly confirms that the previous catalogue reopened. Unresolved recovery retains the archive/rollback payload, reports both errors plus recovery location, clears database access and sets session-only recoveryRequiresReview. Settings keeps errors/guidance readable while disabling affected sharing, backup, restore and maintenance controls; it suppresses the archive retry explanation in that state. This adds no manual repair wizard or durable restart recovery. Do not infer that a restart resolves incomplete recovery.

The temporary initializer can inject a one-shot rollback error in addition to the earlier installation fault; normal startup/preferences/launch arguments cannot enable either. Existing successful-rollback tests now assert the typed outcome and message. New parameterized tests cover incomplete recovery for both restore types, validate retained recovery payloads, both error details, idle queue, review-required state and refusal of catalogue edits. No real filesystem permissions or NAS failures are synthesized on user data.

Full suites passed: Debug **212 tests/45 suites**, Release **208/44**. Final move-error handling/message-retention polish was followed by incremental build, Release packaging and all **9 focused recovery tests** passing in both configurations. The session review-required flag derives from a retained recoveryReviewMessage, so ordinary background backup status cannot overwrite the retained recovery location. Logs `/private/tmp/musiclibrary-063-*.log`. Native guidance/disabled-control/error rendering remains pending. Prior backup verification, reset/root preservation and post-copy rollback regressions remain applicable.

Artifact: `build/Music Library 0.63.app` passed plist lint, version 0.63/build 64, strict deep signature and whitespace checks.

Limits: no forced partial-copy matrix, rollback failure after partially moving originals, process termination/restart recovery or global exclusion of unrelated scans/edits. Full Tab/VoiceOver, multiple windows/sheets, long queues, R7 drag and real audio/NAS/iPad remain open. Full R8 is not claimed complete.

Next: **native recovery-message presentation using isolated/synthetic outcomes**, checking selectable error details, blocked retry and successful-rollback wording in light/dark compact Settings. Preserve confirmation and recovery files; do not trigger failures on personal data. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 forced installation rollback and connection lifetime fix

Current slice: **Music Library 0.62 (build 63)**, schema **17**. Tests use only validated temporary recovery fixture directories, catalogues and artwork; no personal catalogue/preferences, media, NAS destination or native app was opened/changed.

Internal recovery composition accepts a default-false one-shot installation fault. Private checks require the configured temporary fixture root and clear the flag before throwing. Complete-archive restore checks after copied database/artwork and database-only restore checks after copied database, before opening/migration. Normal initializers, launch arguments and preferences cannot enable the fault. Both checks lie inside existing rollback catch boundaries; verification and recovery creation still happen first.

Two new integration tests verify the exact injected error, then reload and check the previous live title/revision, appropriate artwork bytes and idle queue. They edit the recovered catalogue and retry successfully with the same source archive/backup. The archive case also verifies the complete pre-restore recovery archive and absence of leftover RestoreRollback staging. This tests post-copy/pre-open failure, not partial copy or failure of rollback itself.

The archive case exposed a production bug: a local MusicDatabase reference retained the old connection throughout file replacement, and forced rollback failed with disk I/O error, leaving LibraryStore without a usable database. Archive restore now checks database presence without capturing it and checkpoints through self.database. Setting self.database=nil can release the original connection before moving files. The final Debug regression now succeeds with a writable recovered catalogue and retry. Other consumers such as scans/edits remain outside the queue; this is not a global connection exclusivity guarantee.

Final Debug suite passed **211 tests/45 suites**; Release passed **207/44**. Incremental build passed. Logs `/private/tmp/musiclibrary-062-*.log`; earlier `/private/tmp/musiclibrary-rollback-*.log` captures the initial failure and diagnosis. No native error/retry walkthrough was performed this service slice. Existing backup read-only verification and reset/root preservation regressions remain applicable.

Artifact: Release package `build/Music Library 0.62.app` passed plist lint, version 0.62/build 63, strict deep signature and whitespace checks.

Pending: forced partial copy, rollback I/O failure, process termination, concurrent unrelated edits/scans, live NAS/device behavior, full Tab/VoiceOver, multi-window/sheets, long queues, R7 drag and real audio acceptance. Typed confirmation, verified recovery and source-file safeguards remain. Full R8 is not claimed complete.

Next: **recovery status/error UX audit against these validated rollback paths**. Distinguish a failed restore with successful recovery from an unresolved recovery failure without overstating safety. Use isolated fixtures and preserve typed/explicit confirmation. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 reset/database restore acceptance and read-only backup verification

Current slice: **Music Library 0.61 (build 62)**; schema **17**. Only temporary integration catalogues, artwork and byte sentinels were used. No native app, personal catalogue/preferences, NAS destination or actual source audio was opened/changed.

Three new RecoveryTransferIntegrationTests exercise public LibraryStore service paths. Reset rejects lowercase/whitespace/empty confirmations before revision changes or Recovery creation. Exact RESET creates a checksum-verified complete recovery archive containing the original catalogue/artwork, empties catalogue/managed artwork and preserves complete registered-root values plus source sentinel bytes. Database-only restore recovers the archived title, leaves current artwork/audio bytes intact and keeps a valid prior database in Recovery. A tampered database backup fails before Recovery creation/replacement, preserving revision/title and permitting later publication. Backup fixture paths contain spaces and URI punctuation.

The tests exposed a real defect: MasterBackupArchive.verify opened the hashed payload as MusicDatabase and migrated it, changing bytes so repeated verification/restoration could fail its checksum. Verification now uses a new MusicDatabase.verifyStandaloneBackupFile helper: immutable URI plus SQLITE_OPEN_READONLY, integrity_check and supported schema validation. It is explicitly for self-contained backup payloads, never live/WAL catalogues. Existing verifyDatabaseFile retains its connection mode; integrity errors now include the underlying SQLite detail. Installation still migrates the copied database. Repeated verification asserts exact payload bytes remain unchanged. The initial plain read-only attempt failed on standalone WAL-header files, resolved with backup-specific immutable mode per SQLite documentation. No checksum bypass or repair of previously changed backups is added.

Final Debug suite passed **209 tests/45 suites**; Release passed **205/44**. Incremental build passed. Logs `/private/tmp/musiclibrary-061-*.log`. Final suite logs supersede diagnostic failures; the first checksum failure demonstrated the regression before the fix. No new native UI check is claimed for this service change.

Artifact: `build/Music Library 0.61.app` passed Release packaging, plist lint, version 0.61/build 62, strict deep signature and whitespace checks.

Limits: these are local success and preflight-refusal tests, not forced installation failure/rollback, interrupted reset recovery, NAS permissions/endurance or live acceptance. Existing typed reset, verified complete recovery, source-file and registered-root safeguards remain. Full Tab/VoiceOver, multi-window/sheets, long queues, R7 drag, real audio/NAS/iPad remain open; full R8 is not claimed complete.

Next: **isolated forced installation-failure rollback coverage** for database/complete-archive restore, with explicit temporary fault injection and retained recovery checks. Do not weaken validation or exercise failures on personal data. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 dark presentation and accessibility inspection

This is a **Debug fixture/validation checkpoint**. User-facing Release remains **Music Library 0.60 (build 61)** at `build/Music Library 0.60.app`; schema **17**. No new Release package/version was produced because production appearance/services did not change. Only the separately identified temporary Debug navigation app was launched. No personal catalogue, preferences, media or sharing destination was accessed/changed.

Debug navigation mode now supports `--dark-appearance-fixture`, applying preferredColorScheme(.dark) only in that branch. Combine with `--compact-settings-fixture --queue-activity-fixture` through the existing script. Normal startup/Release and the Mac's theme are unchanged. No new domain tests were added for this appearance-only modifier.

Native evidence: General cards/text were readable in compact dark appearance at revision 499/241 issues. Started synthetic queue and used shortcut 6: recovery header/explanations and Running/Waiting labels remained readable with icons/text, without obvious overlap. Shortcut 2 opened Library Health: recorded issue count, caveat, long album title and issue groups were visible; AX exposed album-specific Show Album descriptions. Shortcut 5 opened unconfigured Sharing; disabled update was visually distinct, and Technical details expanded through its AX action with expanded/collapsed state exposed. Three Finish actions progressed sharing → archive restore → database backup and removed the panel at idle. Shortcut 1 returned to unchanged revision 499/241 issues. No chooser, file export, restore, cleanup, reset or actual publication ran. Fixture quit and was confirmed absent from running apps; no helper crash.

Required validation passed: Debug **206 tests/45 suites**, Release **202/44**, incremental build and whitespace check. Logs `/private/tmp/musiclibrary-dark-*.log`; temporary fixture built/signed through the documented script. Prior compact/light and direct keyboard shortcut evidence remains applicable.

Acceptance limits: screenshots are a visual inspection, not numerical contrast certification. AX labels and expanded state are not spoken VoiceOver/rotor/announcement evidence. Full Tab traversal, disclosure keyboard activation, errors/success states in dark appearance, increased contrast/reduced motion and long queues remain pending. Multiple-window/sheet isolation, forced installation rollback, database-only restore/reset, R7 drag, audio/NAS and iPad remain open. Full R8 is not claimed complete.

Next: **isolated reset/root-preservation and database-only restore acceptance** using the existing temporary recovery composition. Expand only fixture/service tests, preserving typed confirmation, verified recovery and source-media safety. Keep full keyboard/VoiceOver acceptance explicitly pending rather than repeat the same inconclusive host traversal. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 direct Settings keyboard navigation

Current slice: **Music Library 0.60 (build 61)**, schema **17**. Only the disposable Debug compact queue fixture was launched for native checks. No personal catalogue/preferences, source audio or sharing destination was opened/changed, and no real recovery/publication operation was run.

The audit confirmed Settings lacked an app-level command. New LibrarySettingsCommands replaces the appSettings command group with Settings… (Command-comma) and adds a Settings Categories menu exposing Command-Option-1…7 in category order: General, Library Health, Playback, Music Folders, iPad Sharing, Backup & Restore, Advanced. A focused-scene callback belongs to LibraryShellView, so commands route through that window's state and disable without a shell (such as unavailable/error fixture scenes). The standard Settings command retains the current category; explicit category commands select it. Navigation clears album detail and selects Settings without executing action buttons. No SQL/service, confirmation, recovery or system focus preference changed.

Native evidence: Command-comma opened General from Albums. Command-Option-6 selected Backup & Restore; with its content list focused, Command-Option-5 selected Sharing. The menu exposed all seven categories; Command-Option-7 selected Advanced (menu AX remained stale until its Cancel accessibility action closed inspection). Started the synthetic queue and used shortcut 6: activity remained one running/two waiting. Opened Fixture Album 001, then Command-comma returned to the previous Backup & Restore category with the queue intact. Finished all three synthetic tasks and shortcut 1 opened General at unchanged revision 499/241 issues. The fixture was quit and confirmed absent from running apps. No chooser, export, restore, cleanup, reset or actual publication ran.

Required checks passed: Debug **206 tests/45 suites**, Release **202/44**, incremental build, Release packaging and whitespace check. `build/Music Library 0.60.app` passed plist lint, version 0.60/build 61 and strict deep signature verification. Logs `/private/tmp/musiclibrary-060-keys-*.log`. No new domain tests were added for scene/menu navigation; native checks validate the route and existing suites cover persistence/queue invariants. Category shortcuts 2/3/4 were listed but not individually executed in this walkthrough; Playback cache inspection was avoided in the fixture.

This adds a direct keyboard route; it does not establish complete Tab/Shift-Tab traversal, disclosure activation or VoiceOver announcements. Multiple-window isolation, disabled-command scenes, sheet interactions, dark appearance, long queues, forced installation rollback, database-only restore/reset, R7 drag and real audio/NAS/iPad remain pending. Full R8 is not claimed complete.

Next: **dark-appearance and accessibility presentation pass using a Debug-only appearance fixture**, then targeted remaining keyboard/VoiceOver acceptance. Keep system-wide settings unchanged and all fixture work isolated from personal data. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 compact layout and partial keyboard acceptance

This is a **Debug fixture/validation checkpoint**. User-facing app remains **Music Library 0.59 (build 60)** at `build/Music Library 0.59.app`; no new Release package/version was produced. Schema remains **17**. Only separately identified disposable navigation fixtures were launched. No personal catalogue/preferences, destination or source media was accessed or changed, and no recovery/file operation was executed.

Debug navigation launch mode now recognizes `--compact-settings-fixture`, applying an exact 980 × 640 content frame before the existing minimum frame. Combine with `--queue-activity-fixture`. Production/Release sizing and controls are unchanged. This explicit layout constraint replaces a failed native resize gesture, which reported windowNotFoundAtPosition; the failed gesture is not compact evidence.

Native evidence in the fixed-size fixture: Backup & Restore header text wrapped cleanly beside the category picker, and running/waiting labels remained readable. Database-only disclosure expanded through its accessibility action; scrolling reached the lower backup/restore controls. Finish controls advanced the synthetic queue and the activity panel disappeared at idle. Both disposable fixtures were quit and confirmed absent from the running-app inventory. No chooser, export, restore, cleanup, reset or publication service was invoked.

Keyboard evidence is deliberately partial: after opening the category menu with the pointer, Down/Return selected Sharing in the first fixture and Backup & Restore in the fixed-size fixture. Tab reached the content list. Further Tab/Shift-Tab/Space attempts did not establish a complete route to the category picker or keyboard-only disclosure activation under the host's current focus configuration. No global keyboard preferences were read/changed and no product focus defect was inferred without evidence. Full keyboard-only acceptance is still pending.

Required checks passed: Debug **206 tests/45 suites**, Release **202/44**, incremental build and whitespace check. No new domain test was added for this Debug-only frame modifier. Logs `/private/tmp/musiclibrary-compact-*.log`; existing fixture script built and strictly signed the temporary app. Previous full standard/light progression and isolated restore/publication tests remain valid.

Next: **focused keyboard traversal/accessibility audit**, including a reproducible focus-state fixture if needed. Establish the app route and host configuration before changing production focus behavior. Dark/VoiceOver, long queues, forced installation rollback, database-only restore/reset acceptance, R7 drag, real audio/NAS and iPad remain open. Full R8 is not claimed complete. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 native queue walkthrough

This is a **Debug fixture/validation checkpoint**. User-facing Release remains **Music Library 0.59 (build 60)** at `build/Music Library 0.59.app`; no new Release package/version was produced because production UI/services did not change. Schema remains **17**. Personal catalogue, preferences, media and destinations were not opened/configured or changed.

The Debug navigation workspace now recognizes `--queue-activity-fixture` and shows explicit synthetic Start/Finish controls above the shell. Debug-only LibraryStore methods require a non-background injected store without a live catalogue URL. They enqueue three held synthetic operations labelled sharing, complete archive restore and database backup; Finish resumes the current continuation. These operations contain no file/publication/recovery calls. The existing launch-mode boundary keeps controls out of normal startup and Release. New navigation-fixture regression steps all three tasks, verifies unchanged catalogue revision and checks a normal store refuses to start synthetic work.

Validation: Debug passed **206 tests/45 suites**; Release passed **202/44**, and incremental build/whitespace checks passed. Logs `/private/tmp/musiclibrary-060-*.log` (060 identifies the checkpoint logs, not a delivered version). The existing script rebuilt and signed the separately identified temporary Debug navigation app before launch.

Native evidence: General initially showed revision 499/241 issues. Sharing showed Running: Shared library update and Waiting: Complete archive restore/Database backup, readable without overlap in the standard-width light screenshot. Navigating to Backup & Restore retained the queue; Finish promoted archive restore to running with backup waiting, then promoted backup. Advanced retained the final active task. Finishing hid the entire activity section. General still showed revision 499/241 issues. No file chooser or actual export, restore, publication, cleanup or reset was invoked. The fixture was quit and confirmed absent from the running-app inventory. Two automation stale-state notices required fresh AX queries; no helper crash occurred.

This proves native standard/light activity progression and category retention, not compact/dark layout, full keyboard-only navigation, VoiceOver announcements, long queues or actual remote I/O. Existing isolated local restore/publication integration remains valid; forced installation rollback, database-only restore/reset acceptance, R7 drag, real audio/NAS and iPad remain pending. Full R8 is not claimed complete.

Next: **compact-width and keyboard activity-panel acceptance** using the synthetic Debug fixture; fix concrete layout/focus findings, then check dark/VoiceOver separately. Preserve production safety boundaries and avoid personal data. Git was synchronized at resume; inspect status for final delivery outcome.

## Previous resume — R8 isolated recovery integration

Current slice: **Music Library 0.59 (build 60)**; schema **17**. Internal fixture composition now runs actual archive export/restore and explicit snapshot publication under a temporary child directory. No personal catalogue/preferences, NAS destination or source audio was opened or changed. No native app was launched.

LibraryStore's internal recovery fixture initializer validates a temporary child before creating its migrated database and managed artwork root. The existing injected-store initializer disables background services and completes startup, so start cannot switch to Application Support. Recovery/support paths resolve to the fixture root; other injected stores without that root now throw instead of falling back to personal Application Support. Fixture export/restore/publication validate containment before access, including existing symlink resolution. Fixture resources inside that root can use ordinary filesystem access; production still requires its existing security scope. Persistent sharing configuration is refused for injected stores and destination resolution returns nil, so tests cannot read or overwrite the user's sharing bookmark.

New RecoveryTransferIntegrationTests use the public production service entry points. One test exports an archive, changes the album title and managed artwork, queues restore behind a suspended synthetic writer, then queues real snapshot publication after restore. It verifies restored title/artwork, matching published revision/content, idle queue and a checksum-verified pre-restore recovery archive. Synthetic NAS-published asset references are seeded directly in temporary SQLite; no audio files exist. The initial test wrongly used a physical-only album, which publication correctly omitted; the fixture was corrected without changing publication scope. A second test tampers with the archived database, verifies refusal without replacing the live catalogue and then publishes successfully. Boundary tests reject outside publication, the temporary root itself and persistent fixture sharing configuration.

Validation: Debug passed **205 tests/45 suites**; after final seed-helper cleanup, all three focused integration tests passed. Release passed **202/44**. Logs: `/private/tmp/musiclibrary-059-*.log`. The final seed helper releases its temporary secondary database before installation. Fixture boundary handling also covers database-only restore; that service's fixture success path is not tested here. This validates local service ordering and preflight refusal, not forced install-failure rollback, automatic scheduling timing or NAS behavior. Master database-only restore, reset/root preservation, native queue appearance, compact/keyboard/VoiceOver, prior R7 drag and device/audio acceptance remain open. Full R8 is not claimed complete.

Artifact: incremental build and Release packaging passed; `build/Music Library 0.59.app` passed plist lint, version 0.59/build 60, strict deep signature and whitespace checks.

Next: **native activity-panel walkthrough using a synthetic suspended queue**, then remaining compact/accessibility acceptance. Keep fixture controls Debug-only and fail closed against personal data. Do not configure personal destinations. Git was synchronized at resume; inspect status for delivery outcome.

## Previous resume — R8 queue activity in Settings

Current slice: **Music Library 0.58 (build 59)**, schema **17**. Validation uses injected operations and existing temporary fixtures, without opening a personal catalogue, selecting a sharing destination or changing source media. No normal app/native fixture was launched this slice; native progress-panel appearance remains pending.

New LibraryTransferActivity is a public Sendable/Equatable snapshot of the active operation kind and FIFO waiting kinds. LibraryTransferQueue emits on enqueue, execution start and completion/cancellation, and LibraryStore publishes the snapshot through a weak callback configured in both production and fixture initializers. Operation kinds cover sharing, database backup, archive export/restore, database restore, reset and cleanup. The snapshot contains labels only, not destination paths or media data. Queue execution order, cancellation behavior and recovery protections remain unchanged.

StorageRootList shows a Catalogue Activity section in Sharing, Backup & Restore and Advanced while service work is active/pending. It distinguishes Running from Waiting entries, including automatic tasks, and explains that waiting requests start after the current task finishes. Existing action-level spinners now say that an update, backup or archive operation was requested rather than claiming a queued request is already writing/verifying/restoring. Local success/error/retry state and confirmations remain as before. No percentages or duration estimates are invented.

The new unstarted-store regression suspends a database-backup operation, enqueues archive restore, checks published active/waiting identity and cancels the waiter; activity must return to idle after the writer completes. It touches no files or preferences. Existing queue ordering/failure and recovery-entry tests continue to apply. Debug passed **202 tests/44 suites**; Release passed **199/43**. Incremental build passed. Logs: `/private/tmp/musiclibrary-058-*.log`.

Artifact: Release package `build/Music Library 0.58.app`, version 0.58/build 59, passed plist lint, strict deep signature and whitespace checks.

Pending: native panel appearance, navigation during running/waiting work, long/compact queues, keyboard/VoiceOver and configured recovery/transfer integration. Scans, arbitrary catalogue edits and other file workflows remain outside this queue. Previous R7 drag/audio/NAS/iPad limitations remain open; full R8 is not claimed complete.

Next: **isolated configured recovery/transfer integration fixture**, then native activity-panel acceptance. Keep all fixtures temporary and fail closed against personal Application Support, preferences and source media. Preserve verified recovery, typed reset and confirmation. Git was clean and synchronized at resume; inspect status for final delivery state.

## Previous resume — R8 recovery/transfer exclusion

Current slice: **Music Library 0.57 (build 58)**; schema **17**. No personal catalogue, source media or sharing destination was used for validation, and no normal app/native fixture was launched.

The audit found that complete archive restore and database restore could replace LibraryStore's database while a background transfer retained the earlier database. Reset could similarly change the catalogue/artwork while sharing or backup was suspended. The shared LibraryTransferQueue now includes complete archive export/restore, database-only restore, reset and safe cleanup. Each public entry point enqueues before resource capture; private helpers preserve the existing operation through verification, local recovery, installation/rollback and reload. RESET is still checked before enqueue. Internal recovery archive creation does not reacquire the queue, avoiding nested acquisition. Reload may schedule background work, which waits behind the current queue turn.

Destination-change refusal now describes sharing, backup and recovery work. Existing Settings progress/errors/retry and confirmation remain. Queue visibility in LibraryStore is internal for injected entry-point tests, not a new public API. No SQL, schema, archive format, checksums, security-scoped access, retention policy, source-file behavior or recovery safeguards changed.

New RecoveryTransferCoordinationTests exercise all five public entry points with an unstarted store and a suspended injected writer. They verify that resource refusal waits for the writer, then the queue releases for later work. No filesystem recovery operation or personal preference resolution occurs in these tests. Existing temporary archive/persistence suites remain applicable. Debug passed **201 tests/44 suites**; Release passed **198/43**. Logs: `/private/tmp/musiclibrary-057-*.log`.

Artifact: incremental build and Release packaging passed. `build/Music Library 0.57.app` passed plist lint, version 0.57/build 58, strict deep signature and whitespace checks.

This excludes the queued sharing/backup operations from these recovery operations. It is not a global catalogue lock: scans, arbitrary edits and other file workflows remain outside the queue. Actual installation/rollback concurrent with configured background publication, native waiting/progress/error appearance, compact/keyboard/VoiceOver, R7 drag, real audio/NAS and iPad acceptance remain pending. Full R8 is not claimed complete.

Next: **expose waiting/running queue state in Settings**, with accurate progress wording, then add an isolated configured recovery/transfer integration fixture. Preserve confirmation/recovery safeguards and avoid personal destinations/data. Git was three commits ahead at resume due repeated GitHub connection timeouts; inspect current status for delivery outcome.

## Previous resume — R8 publication/database-backup service queue

Current slice: **Music Library 0.56 (build 57)**, canonical packaging plist. Schema remains **17**. No personal catalogue, source media or sharing destination is used for development checks. No normal app/native fixture is launched for this service slice.

The audit found that the session-local Settings click guard does not cover automatic publication, daily master backup or termination flush. These call LibraryStore directly and previously could overlap file publication or backup retention. New `LibraryTransferQueue.swift` provides a main-actor FIFO chain. LibraryStore routes public explicit-destination publication, publish-now and create-master-backup-now through it. Automatic/daily/flush callers already use those entry points, so they receive the same ordering. Private uncoordinated helpers avoid reacquiring the queue. Complete operations, including publication/preferences status updates and master backup retention, stay within their turn.

Destination configuration now refuses while queue work is running or waiting, before creating a bookmark or changing preferences. A failed writer releases the queue for later operations. Cancellation of a waiter does not cancel earlier work; its operation is skipped when its turn arrives. Running operations retain their existing cancellation behavior; this does not promise interruption or rollback of detached I/O. The queue clears its completed tail when the last request finishes. Settings still provides local progress/error/retry feedback through its existing coordinator.

Regression tests inject suspended/failing operations, assert ordering and result propagation, verify retry after failure and cancellation isolation. No real publication or backup destination is configured. Existing archive/publication/persistence tests retain temporary fixtures. Debug passes **200 tests/43 suites**; Release passes **197/42**. Final test warning cleanup was followed by the two focused queue tests and full Release suite. Incremental build passes. Logs: `/private/tmp/musiclibrary-056-*.log`.

Artifact: Release package `build/Music Library 0.56.app`; plist lint, version 0.56/build 57, strict deep signature and whitespace checks passed.

Scope limit: archive export/restore, catalogue reset, scans and unrelated mutations do not acquire this queue. This is not a global catalogue lock, nor proof that recovery and automatic background jobs cannot overlap. Native configured-destination timing, queued progress wording, destination-change error appearance, archive rollback and prior R7 drag/audio/NAS/iPad acceptance remain pending. No source-audio behavior, archive format, permission verification, recovery or retention policy is changed.

Next: **audit archive restore/reset versus background transfer exclusion**, then implement the smallest service-level protection with disposable regression coverage. Do not run destructive acceptance on personal data. Full R8 remains open. Two prior checkpoints were local at resume because GitHub pushes timed out; inspect Git for current delivery state.

## Previous resume — R8 complete-archive feedback

Local app: **Music Library 0.55 (build 56)** at `build/Music Library 0.55.app`, packaged by the existing script. Schema remains **17**. No personal catalogue, source audio or sharing destination was used for validation. No normal app or native fixture was launched this slice; native archive progress/error/retry appearance remains pending.

`SettingsTransferTasks` now includes independent archive export and restore feedback. `SettingsDataSafetySections` places each operation's indeterminate progress, success or selectable error beside its button. Failed operations offer Retry Archive Export/Restore. The former shared archive success string and global error alert for these two operations are replaced by local state; this is session feedback, not durable recovery history. Sharing and database-backup feedback remain separate.

`StorageRootList` checks the synchronous manual-task guard before opening archive selection or executing a confirmed restore. Both archive operations also retain the existing maintenance flag, released in defer on success/error. Restore selection is cleared after an attempted operation, including failure. Retry opens the archive chooser again and still requires the existing destructive confirmation. Export retry opens the destination chooser. Cancelling either chooser leaves earlier feedback unchanged and executes no service. Buttons remain disabled while manual transfers/maintenance run; descriptions and existing recovery safeguards remain intact.

Publication, daily backup, archive verification, security-scoped access, checksums, archive formats, recovery archive creation and rollback were not changed. The coordinator still guards manual Settings submissions only; it does not serialize background services or all catalogue mutations. The new injected regression covers archive/manual cross-action rejection, failed restore guard release, retry and independent export result retention. Existing archive/recovery tests continue to use temporary data.

Validation: `swift test` passed **198 tests/42 suites** and `swift test -c release` passed **195/41**; incremental `swift build` passed. Logs: `/private/tmp/musiclibrary-055-*.log`. Native cancellation, running/error/retry rendering, compact/appearance/keyboard/VoiceOver and actual restore rollback remain separate acceptance. Carry prior R7 drag, real audio/covers/NAS and iPad limitations forward.

Artifact verification: plist lint, version 0.55/build 56, strict deep code signature and whitespace checks passed.

Next: **R8 background/manual publication and backup coordination audit**, then a focused service-level guard slice with injected/temporary regression coverage if needed. Do not configure personal destinations or execute destructive acceptance on personal data. Complete native recovery acceptance remains open; full R8 is not claimed complete. Queue editing, track-specific credits, providers and device acceptance remain deferred. Previous checkpoint 4b5d890 was local at resume; its push failed due GitHub connectivity. Check Git for current remote delivery status.

## Previous resume — R8 manual sharing and database-backup feedback

Delivered local Release app: **Music Library 0.54 (build 55)** at `build/Music Library 0.54.app`, using the canonical plist and packaging script. Schema remains **17**. No personal catalogue, source audio or personal/NAS sharing destination was opened/configured/published during validation. Automated transfer tests inject operations only; they do not invoke publication or database backup on user data.

New `Sources/MusicApplication/SettingsTransferTasks.swift` provides session-only, main-actor feedback for explicit sharing and database-backup actions. Separate idle/running/success/failure states retain each category's result. The running guard is set synchronously before Task creation, so repeated or cross-category manual submissions cannot queue while the first action suspends. Explicit retry clears only that action's previous error. It is owned by the retained StorageRootList, rather than a category's conditional view, and keeps running when categories change. No service or destination ownership is moved into the coordinator.

`SettingsDataSafetySections.swift` shows indeterminate progress, selectable local errors, success and Retry Update/Retry Database Backup beside the actions. Manual action failures no longer require dismissing the global alert. Current service status and later automatic publication failures remain visible after local completion. Destination selection, complete-archive/database restore and maintenance entry controls disable during manual transfers; existing maintenance blocks new manual transfers. Database-only restore now uses the existing maintenance flag until success/failure. Verification, archive formats, backup retention, security-scoped access, recovery creation/rollback and source-file protections remain in their existing services.

This is a manual UI submission guard, **not global service serialization**: automatic publication/daily backup and unrelated catalogue mutations retain existing scheduling and concurrency. Feedback is session-local, not durable transfer history; complete-archive failures still use existing alert handling. Do not infer stronger race/recovery guarantees from the UI changes.

Validation: three injected-operation tests cover a suspended action rejecting duplicate/cross-category submissions, failure/retry state transitions, guard release and independent category results. `swift test` passes **197 tests across 42 suites**; `swift test -c release` passes **194 across 41** (three DEBUG fixture checks differ). Final service-status visibility polish was followed by incremental Debug build and Release packaging. Logs: `/private/tmp/musiclibrary-054-*.log`. Native disposable fixture checks confirmed unconfigured sharing/update and database-backup guards, collapsed/expanded database-only options, exclusions and usable complete-archive actions; no file chooser, transfer or restore was executed. Fixture quit; the subsequent AX read reported procNotFound, consistent with the closed app. Running/error/retry presentation is covered by injected state tests, not a native configured-destination walkthrough.

Artifact checks: packaged plist lint, version **0.54/build 55**, strict deep code-signature verification and `git diff --check` passed. Running/error/retry state transitions are tested with injected operations; their native appearance remains pending.

Pending: configured real publication/backup and destination failure/retry, broader background/manual coordination, actual restore/rollback/busy-state navigation, narrow/appearance/keyboard/VoiceOver, R7 drag, real audio/covers/NAS and iPad acceptance. Preserve prior R8 and R7 limitations; full acceptance is not claimed.

Next: **R8 complete-archive task-local failure/retry feedback**, preserving selection, confirmation and verified recovery safeguards. Use injected/temporary fixtures; do not perform destructive acceptance on personal data or configure a personal sharing destination. Background/manual service coordination requires its own focused slice and regression coverage. Queue editing, track-specific credits, internet lyrics, release-ID association and device/destructive acceptance remain deferred.

## Previous resume — R8 actionable Library Health and accurate Settings descriptions

Delivered Release local app: **Music Library 0.53 (build 54)** at `build/Music Library 0.53.app`, versioned through the canonical packaging plist and existing script. Schema remains **17**. Only the separately identified disposable Debug navigation fixture was launched; the normal app, personal catalogue and source audio were not opened. Native checks browsed metadata and routes only: no recheck, scan, repair, export, sharing, restore or reset was performed. No provider, distribution archive or notarization was added.

General's Library Health card is now a labelled plain button with a recorded-issue count and View recorded issues affordance, replacing the inert Review below/Healthy text. It opens a dedicated Library Health Settings category rather than Advanced's destructive maintenance section. New `LibraryHealthIssuesView.swift` reads the existing published issue snapshot, groups findings in `LibraryHealthKind.repairPriority` order, sorts titles with an album-ID tie-breaker and retains original issue/album identities. The page explicitly distinguishes recorded findings from a live file/connectivity check; its no-issue state does not claim that files or roots were verified. Existing Advanced diagnostics remain unchanged; duplicate/import/relink collections outside this issue snapshot are not newly consolidated.

Show Album links validate against full active catalogue IDs and use the existing retained Settings-origin album route, not global Albums search. Back returns to Library Health and preserves its native issue-list scroller. Open Music Folders switches category to the existing explicit permission/recheck controls; browsing the new page itself does not call scanning, relinking or other repair services. Settings now retains its original StorageRootList under the Health page, disabled/hidden from interaction, so the navigation does not dispose local recovery/busy state. General/Playback summaries now accurately describe overview/exports and DSF cache instead of absent display/player preferences. JSON/CSV wording explains records-only export versus recovery archive/artwork/audio. No persistence, schema, playback, preference or service APIs changed.

Relevant files: new health view, shell/Settings category/workspace/card wiring, packaging plist and build/spec/test guides. No new automated tests were added for this presentation/navigation slice; existing read-only metadata, navigation isolation, archive/recovery and persistence suites remain applicable. `swift test` passes **194 tests across 41 suites**; Release passes **191 across 40** (three DEBUG fixture checks differ). Final singular/plural label polish was followed by incremental Debug build, native checks and Release packaging. Plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-053-*.log`.

Native disposable evidence: General showed revision 499 and 241 recorded issues; clicking its health card opened the dedicated page, with one partial-availability finding followed by 240 missing-artwork findings and no cleanup/reset controls. Scrolled to album 005, opened it, then Back returned to Library Health at the same visible position (005 first fully visible). Scrolled up, used Open Music Folders and inspected the empty-folder/access controls without executing them. General still showed revision 499 and 241 issues with the corrected export description. Fixture closed; no helper failure. This verifies the populated route and retained visual scroll, not all status classifications or actual file health.

Pending: empty/single-issue/inactive-album and same-name identity variants, compact/light-dark/keyboard-only/VoiceOver, actual in-progress recovery-state navigation, populated NAS access/recheck, R7 drag gestures, real covers/audio and iPad acceptance. Carry 0.52 configured sharing, archive success/failure/rollback and busy/error-coordination limits forward; full R8 is not claimed complete.

Next: **R8 task-local progress and error/retry handling for sharing and database-only backup**. Preserve service validation, recovery/retention and no-source-write rules. Use injected/temporary fixtures for any execution; do not configure or publish to a personal/NAS destination during validation. Queue editing/Play Next, track-specific credits, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R8 clearer recovery and sharing Settings

Delivered Release local app: **Music Library 0.52 (build 53)** at `build/Music Library 0.52.app`, versioned through the canonical packaging plist and existing script. Schema remains **17**. Only separately identified disposable Debug navigation fixtures were launched; the normal app, personal catalogue and source audio were not opened. Native checks cancelled every file chooser without selecting a backup/archive/destination. No restore, reset, export, publication, provider request, distribution archive or notarization was performed in native checks. Automated archive/recovery tests still use temporary data.

The R8 source audit in BUILD_PLAN records all six Settings routes without claiming them complete. General lacks the display preferences implied by its summary and says Review below although health issues are in Advanced. Playback currently exposes DSF cache controls, not broader preferences. Music Folders has toolbar Add/scope/rescan/rename/access checks; permission/reconnect acceptance remains open. Advanced has existing issue/recovery/history groups. The first implemented slice prioritizes distinguishing complete recovery from database-only backup and sharing.

New extracted `SettingsDataSafetySections.swift` puts complete database-plus-managed-artwork archive export/restore first, explicitly excluding source audio and recommending a separate music-file backup. Complete archives do not require sharing setup. Database-only backup starts collapsed under Other Backup Options, states that artwork/audio are excluded, explains its existing MasterBackups/shared-destination dependency and retains the disabled create action when unconfigured. Archive controls disable during the existing maintenance busy flag. Local presentation state captures successful archive export/restore feedback beside the action, rather than showing unrelated global cleanup/reset status; it is not persistent backup history. Database-only restore confirmation now explicitly describes its limited scope and keeps the existing verification/Recovery behavior.

iPad Sharing now explains read-only catalogue publication versus recovery, uses Choose Sharing Folder/Update Shared Library/Retry Update, and collapses revision details. Destination, last-success date and failure remain visible; the existing unconfigured-destination update guard remains. Selectors, confirmation sequence, service APIs, checksums, recovery archives, archive formats, retention, registered roots, exact reset confirmation and source-file behavior are unchanged. Relevant files: new extracted sections, shell/StorageRootList, packaging plist and build/spec/test guides. No new tests were added for this presentation-only slice; existing complete archive, database backup and recovery regressions run unchanged.

Validation: final `swift test` passes **194 tests across 41 suites**; Release passes **191 across 40** (three DEBUG fixture checks differ). Incremental build, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-052-*.log`. Initial fixture screenshots confirmed complete-first placement, collapsed database options, expanded exclusions/setup explanation, disabled database-only backup and disabled shared-library update without a destination. Technical details expanded to revision 499/last shared never. Database restore and sharing destination choosers cancelled cleanly. Visual review found unrelated cleanup status, corrected to archive-local feedback; a fresh final fixture confirmed its absence, cancelled complete archive export and restore choosers, and returned to General at unchanged revision 499. Both fixtures closed; no helper failure.

Pending: actual archive feedback after success/failure, configured sharing/retry, backup/restore execution and rollback, busy/error coordination, narrow/appearance/VoiceOver/keyboard checks and broader R8 recovery acceptance. Carry R7 native drag acceptance, real cover/audio/NAS and iPad limitations forward; these are not resolved by Settings wording.

Next: **R8 General health navigation and honest category/export descriptions**. Make the health summary lead to the actual issues, not Review below or an unrelated destructive section; preserve Settings/album Back context. Correct General/Playback summaries to current capabilities unless implementing the missing preferences explicitly. Do not weaken recovery guards or run destructive checks on personal data. Queue editing/Play Next, track-specific credits, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R7 compact playlist row actions and album navigation

Delivered Release local app: **Music Library 0.51 (build 52)** at `build/Music Library 0.51.app`, versioned through the canonical packaging plist and existing script. Schema remains **17**. Only the separately identified disposable Debug navigation fixture was launched; the normal app, personal catalogue and source media were not opened. This presentation slice adds no SQL/schema, queue, provider, source-file mutation, distribution archive or notarization. Native drag acceptance from 0.50 remains pending; continuing this independent row-action slice does not establish it.

New extracted `PlaylistEntryActions` gives listening-mode rows one fixed-footprint ellipsis menu: Play from Here, Show Album, Organize Tracks and Remove from Playlist… . It has track-specific help/accessibility identity and no extra stretched menu indicator. Existing visible Play stays available. Menu playback uses the existing selected-entry UUID resolver rather than first matching track ID. Show Album uses full active track metadata, validates the active album again on click and calls the shell's existing retained playlist-origin album route. It does not inherit global Albums search; missing metadata disables the link. Back retains the playlist origin instead of routing to Albums. Organize replaces secondary menus with the existing explicit Earlier/Later/Remove and drag controls, not a second set of actions.

Menu removal captures the specific PlaylistItem and opens the existing confirmation describing entry-only scope. Cancel leaves entries unchanged; confirmation calls the existing LibraryStore removal path, retaining catalogue tracks and other entries. Existing outer busy guards and removal confirmation behavior are unchanged. No new persistence or playback APIs were introduced. Relevant files: new `Sources/MusicLibraryMac/PlaylistEntryActions.swift`, shell/PlaylistDetail, packaging plist, BUILD_PLAN, IMPLEMENTATION_SPEC and MAC_AND_NAS_TESTING. No new automated tests were added for the presentation-only component; existing duplicate-entry removal/playback and full-catalogue metadata regressions remain applicable.

Verification: `swift test` passes **194 tests across 41 suites**; `swift test -c release` passes **191 across 40** (three DEBUG fixture checks differ). Incremental `swift build`, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-051-*.log`. Native disposable checks created Fixture row actions, added three synthetic no-copy tracks and inspected a screenshot confirming compact row ellipses. Show Album opened Fixture Album 240 with all three tracks; Back returned to the same playlist. Added a second opening entry (four total), cancelled its removal (four retained), then confirmed removal from that second row (three retained, first opening/adagio/finale unchanged). Organize from the menu showed the explicit controls and removed the row menus; disabling Organize restored them. Play from Here showed the existing no-currently-playable-tracks error without changing contents. Show Album after removal still showed all three catalogue tracks. Fixture closed; no helper failure.

Pending: manual/native drag before-row/end acceptance from 0.50, compact/long-title resizing, missing/deleted-album menu state, retained scroll/organize context under broader navigation, busy/error races, keyboard-only/VoiceOver/light-dark, real covers/audio/NAS and iPad acceptance. Current native evidence proves menu routing and fixture entry scope, not successful real-audio playback or complete R7 acceptance.

Next: **R8 Settings category/action audit**, using source and disposable fixtures to identify the first incomplete wording or recovery-flow slice. Keep publication distinct from backup, preserve verified-archive/reset/restore guards and registered roots, and do not perform destructive checks on personal data. Carry outstanding R7 acceptance forward. Queue editing/Play Next, track-specific credits, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R7 guarded playlist drag reorder; native gesture acceptance pending

Delivered Release local app: **Music Library 0.50 (build 51)** at `build/Music Library 0.50.app`, versioned through the canonical packaging plist and existing script. Schema remains **17**. Only the separately identified disposable Debug navigation fixture was launched; the normal app, personal catalogue and source media were not opened. No provider, audio/file mutation, queue editing, distribution archive or notarization was added.

Organize mode now shows entry drag handles, a before-row insertion highlight and an explicit Drop here to move to end area. Earlier/Later and entry-only Remove remain available. Listening mode hides handles/end target and refuses drop mutations. New app-specific Codable/Transferable `PlaylistDragPayload` carries only playlist/entry UUIDs plus the drag-start expected entry order, not audio, artwork or file URLs. The view refuses busy, multiple or cross-playlist payloads and detects changed displayed order before submitting. Accepted asynchronous work uses the existing busy banner and inline error/Refresh Contents recovery; visual order is refreshed from LibraryStore, not optimistically rewritten.

New MusicDatabase before-target/end overload validates active playlist, complete expected UUID order, reader consistency and source/target membership inside one write transaction. Removing the source before computing the target index provides predictable insertion-before semantics in either direction; nil target means end. Successful moves preserve duplicate track occurrence UUIDs, normalize deletion-created position gaps and journal changed positions in one revision. Self-drops and unchanged-order drops return without a revision or gap-only rewrite. Invalid/stale/foreign requests make no writes. Existing adjacent and absolute-position callers retain their behavior. Views still contain no SQL; LibraryStore remains the mutation/reload boundary. Saved playback queue and source files are unchanged.

Relevant files: new Mac payload, PlaylistDetail, LibraryStore, SQLiteDatabase, new `PlaylistDragReorderTests`, packaging plist and implementation/build/test guides. Two disposable integration regressions cover moving a duplicate occurrence before the first row and to end, entry identity/count/order, gap normalization, one-revision movement, self/adjacent-unchanged/end no-ops, stale/reversed/incomplete order, missing/foreign source or target and deleted-playlist refusal. They verify saved order/revision and source track preservation, but do not exercise native drag decoding or gesture delivery. `swift test` passes **194 tests across 41 suites**; Release passes **191 across 40** (three DEBUG fixture checks differ). Incremental build, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-050-*.log`.

Native disposable evidence: created Fixture drag order, added all three synthetic tracks and inspected visible handles, end target, explanatory text and boundary controls in Organize. Three coordinate drag attempts (including raising the window before retry) produced no order change, so native drag acceptance is **inconclusive**, not passed; no helper crash occurred and the cause is not diagnosed as a tool versus app issue. Earlier moved finale before adagio; Later restored opening/adagio/finale. Count and duration stayed constant. Disabling Organize hid handles/end/move/remove controls. Fixture closed. Before-row/end gesture success, hover feedback, cancellation, stale/cross-playlist/native external-drop refusal, scrolling, busy/error races, keyboard/VoiceOver and appearance/resize acceptance remain pending.

Next: **manually validate the 0.50 drag gesture before claiming this slice fully accepted**: Organize, drag a handle before another entry, then onto the end area. If it fails manually, inspect native drag/provider/hit-testing before continuing. After that, consolidate playlist row secondary actions in listening mode while preserving organize controls and entry-only removal. Queue editing/Play Next, track-specific credits, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R7 playlist Shuffle and duplicate-occurrence safety

Delivered Release local app: **Music Library 0.49 (build 50)** at `build/Music Library 0.49.app`, versioned through the canonical packaging plist and existing script. Schema remains **17**. Only the separately identified disposable Debug navigation fixture was launched; the normal app, personal catalogue and source music were not opened. No provider, source-file mutation, queue editor, distribution archive or notarization was introduced.

Playlist Detail now offers Shuffle alongside Play/Add/Organize in the existing responsive action strip. Empty playlists disable it; nonempty playlists still resolve through LibraryStore's active-playlist and existing playable-entry path, preserving unavailable-entry skipping and explicit file-resolution safeguards. All-unplayable resolution shows the existing error before replacing a queue. Successful Shuffle supplies a randomized permutation of all resolved occurrences to PlaybackController before the first audio preparation, so the first song is not fixed. Normal Play and direct-row playback retain their supplied starting index/order and reset shuffle as before. Repeat mode is preserved. Saved playlist membership, order and catalogue revision are not shuffled.

The shared controller's previous shuffle toggle filtered by track ID and could lose repeated copies of the current track. It now tracks original queue-position indices alongside the resolved tuples. Toggling shuffle moves the exact current occurrence to the front and randomizes the remaining positions, retaining every duplicate. Turning shuffle off restores the original resolved order at the exact playing occurrence, without another audio preparation or restart. URLs and CUE bounds travel with their tuples. This fix also applies to existing album/queue toggle callers; album Shuffle's existing first-track-start workflow was not redesigned. The occurrence permutation is session-local, not a new persisted queue format. After restart, existing restoration still treats the restored snapshot as the original baseline and uses its existing track-based tuple resolution; preservation of a pre-shuffle original order across restart is not claimed.

Relevant files: PlaybackController, shell/PlaylistDetail, new `PlaybackShuffleTests`, packaging plist and implementation/build/test documentation. Two injected-controller regressions use isolated UserDefaults and synthetic URL labels with system integration/preloading disabled: repeated toggles preserve duplicate count and exact second occurrence without another load; shuffled start loads once, retains every distinct occurrence URL while selecting the queue, unshuffles at the selected original position, preserves repeat, persists the queue and rejects empty input without replacing it. They never prepare actual audio. Existing queue selection/generation and playlist identity tests also pass. `swift test` passes **192 tests across 40 suites**; Release passes **189 across 39** (three DEBUG fixture checks differ). Incremental build, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-049-*.log`.

Native disposable evidence: screenshot inspected the empty header with disabled Play/Shuffle and readable action strip. Added all three synthetic no-copy tracks, clicked Shuffle and inspected the no-currently-playable-tracks alert. Dismissing it retained opening/adagio/finale order, count 3 and Known duration: 3:05 (2/3 entries). Fixture closed; no helper failure. Successful native shuffle/real audio/CUE playback, existing-queue refusal, compact stacking, VoiceOver/keyboard-only, pending-load/preload races, appearance/resize, large libraries, real covers and NAS/iPad acceptance remain pending; see MAC_AND_NAS_TESTING.

Next: **playlist drag reorder in Organize mode**, retaining Earlier/Later as the keyboard-accessible fallback. Validate complete displayed entry UUID order and active playlist transactionally, preserve duplicate occurrences and reject stale/cross-playlist drops without partial writes. Queue editing/Play Next, track-specific credits, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R7 atomic multi-track Add Tracks

Delivered Release local app: **Music Library 0.48 (build 49)** at `build/Music Library 0.48.app`, versioned through the canonical packaging plist and existing script. Schema remains **17**. Only the separately identified disposable Debug navigation fixture was launched; the normal app, personal catalogue and source music were not opened. No provider, source-file mutation, audio probe, archive or notarization was added.

Add Tracks now uses labelled checkboxes with Select Matching, Clear Selection, selected-count feedback and an Add N Tracks button. Choices persist across search; a hidden count explicitly identifies selected tracks not currently visible. Select Matching unions the visible results with existing hidden selections, while Clear Selection clears both. Initial submission captures tracks in the full catalogue browse order (album title/ID, disc/track number/ID), independent of click order and current search. A selected track no longer in the snapshot produces an explicit reselect instruction rather than being silently skipped. Duplicates already in a playlist remain permitted through new entry identities; a picker selects each catalogue track once per submission.

New `PlaylistTrackAddition` carries stable UUIDs for the captured request. LibraryStore submits one batch and reloads once. MusicDatabase validates the active playlist, every active track, distinct entry UUIDs and existing ownership in one transaction before writes. A new request appends all entries in supplied order and journals one revision. A fully saved matching request returns without another revision; a partly saved request refuses further insertion and requests review, preventing silent partial completion after intervening edits. Existing single-track callers delegate to the same primitive. Once an attempt is captured, selection/search controls stay locked for retry; all controls and interactive dismissal are disabled while saving. After failure Cancel remains available. Playback, entry ordering/removal, root-relative asset references and audio files are unchanged.

Relevant files: domain Playlist, SQLiteDatabase, LibraryStore, PlaylistTrackPicker, new `PlaylistBatchAdditionTests`, packaging plist and implementation/build/test documentation. Two temporary integration checks cover append order, duplicate tracks/distinct IDs, one-revision insertion, snapshot refresh, revision-free retry, empty/repeated-ID/late-invalid-track/cross-playlist collision refusal, partial saved request refusal and inactive album/playlist guards. The retry test resubmits a committed request; it does not inject a LibraryStore reload failure or a mid-insert SQLite failure. `swift test` passes **190 tests across 39 suites**; Release passes **187 across 38** (three DEBUG fixture checks differ). Incremental build, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-048-*.log`.

Native disposable evidence: minimum-width picker screenshot shows legible controls and metadata. Selected adagio then opening, searched finale and confirmed 2 selected/2 hidden/Add 2; Select Matching changed to 3 selected, Clear cleared all and disabled Add. Repeated reverse selection with hidden results, submitted and inspected opening/adagio order with Duration: 3:05. Select-all then Cancel retained two entries. A fresh select-all submission produced five entries including duplicates and Known duration: 6:10 (4/5 entries). Fixture closed; no helper failure. Native failure/retry/busy-dismissal races, VoiceOver/keyboard-only, appearance/resize/large selection, real cover rendering and audio/NAS/iPad acceptance remain pending.

Next: **playlist Shuffle** as the next planned listening action, using existing playback resolution/controller while preserving saved playlist order and duplicate-entry semantics. Queue editing/Play Next, track-specific credits, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R7 playlist cover collage and header polish

Delivered Release local app: **Music Library 0.47 (build 48)** at `build/Music Library 0.47.app`, versioned through the canonical packaging plist and existing script. Schema remains **17**. Only the separately identified disposable Debug navigation fixture was launched; the normal app, personal catalogue and source media were not opened. No provider request, artwork fetch/generation/mutation, audio probe, retagging, distribution archive or notarization was added.

New pure `PlaylistArtworkSelection` chooses up to four existing selected managed album-front paths in displayed playlist order. Album IDs are deduplicated, so repeated entries and different tracks on one album occupy one tile. Missing active-track metadata, absent fronts and whitespace-only paths are skipped; additional covered albums beyond four are ignored. Selection uses the full active metadata/cache, not global Albums search. It does not check file existence while selecting or repair references. An unreadable selected image uses the existing renderer's fallback rather than selecting another cover silently.

Browser and detail share new `PlaylistArtworkView`, with a single full cover, two halves, asymmetric three tiles or four quadrants. No-cover/empty playlists use a gradient playlist placeholder. Existing `AlbumArtworkImage` performs the file reads and retains loaded-path/cancellation guards. Covers are decorative and accessibility-hidden beside the accessible playlist identity. Detail now groups title, count, duration and recorded audio totals beside a larger cover, with Play/Add/Organize in a separate action strip that falls back to a vertical layout when horizontal space is insufficient. Long title text wraps. Empty-browser guidance now describes opening the playlist to add tracks in place. Entry identity, mutation guards, duration/status calculation and playback/controller semantics are unchanged.

Relevant files: new domain selection, shared Mac artwork view and domain tests; PlaylistBrowserView and shell/PlaylistDetail; packaging plist; BUILD_PLAN, IMPLEMENTATION_SPEC and MAC_AND_NAS_TESTING. Three pure regressions cover deterministic order/four-cover cap, repeated entries/same-album tracks, missing metadata/fronts/blank paths and empty selection. `swift test` passes **188 tests across 38 suites**; Release passes **185 across 37** (three DEBUG fixture checks differ). Incremental `swift build`, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-047-*.log`.

Native disposable evidence: created a long-name playlist, inspected the wrapped empty header/placeholder and disabled Play, opened Add Tracks and added the synthetic opening. Screenshot confirmed Duration: 2:03, 0/1 recorded available, separated actions, readable row and no overlap. Organize revealed disabled first/last movement controls and Remove; Back showed the matching browser placeholder/count/duration. Fixture closed; no helper failure. Real one/two/three/four-cover rendering and unreadable-image fallback, compact-width stacking, resizing, VoiceOver/light-dark, rapid cover/order changes, large libraries and real audio/NAS/iPad acceptance remain pending; pure selection tests are not native rendering proof.

Next: **multi-selection in Add Tracks**, with clear selected-count feedback, deterministic insertion order and atomic/idempotent persistence/retry protections. Keep duplicate-entry semantics, active-target/track validation, busy dismissal protections and no source-file writes. Track-specific credits, Shuffle, queue editing/Play Next, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R7 recorded playlist status and duration

Delivered Release local app: **Music Library 0.46 (build 47)** at `build/Music Library 0.46.app`, versioned through `Packaging/MusicLibraryMac-Info.plist` and the existing packaging script. Schema remains **17**. Only disposable fixtures were used; the normal app, personal catalogue and source media were not opened. No provider, file scanning/probing, retagging/movement, distribution archive or notarization was introduced.

Playlist and Add Tracks rows now distinguish Audio available (catalogue), Music folder offline, Folder permission required, Audio unavailable, No digital copy and unknown status. The track browse query joins the same first asset ordered by ID that the current playback resolver selects, plus its stored root status. This is not any-available-copy selection or a live file check. Offline/permission root state takes precedence over stored asset state, and rendering never rewrites or removes an asset reference. Playback remains explicit and still resolves/verifies files through existing services; no controller, engine or queue behavior changes are included.

New pure `PlaylistBrowseSummary` totals durations per entry, including repeated tracks, and counts recorded-available entries. Empty playlists omit totals; all-unrecorded durations say Duration not recorded; incomplete data says Known duration with a recorded/total-entry fraction. Integer overflow is guarded and displays an unavailable-total explanation rather than wrapping. Deleted/out-of-snapshot album metadata contributes unknown duration/status, not a fabricated zero duration. Track duration formatting also avoids truncating very large minute values. Browser rows and detail use the same summary; detail adds recorded available-entry counts, with catalogue status explicitly labelled. Existing guarded LibraryStore metadata reload supplies the values independently of global Albums search.

Relevant files: `TrackBrowseSummary.swift`, new `PlaylistBrowseSummary.swift`, SQLiteDatabase, PlaylistBrowserView/PlaylistTrackPicker and shell/PlaylistDetail. Two new domain checks cover status precedence, absent/unknown cases, duplicate totals, partial/all-missing/empty duration and overflow. One disposable SQLite integration uses synthetic metadata-only import references to verify available/permission/missing/offline transitions, read-only revision stability and preserved stored asset state/reference after disconnecting the root. It intentionally has no actual audio file: this proves recorded status, not playback. `swift test` passes **185 tests across 37 suites**; Release passes **182 across 36** (three DEBUG checks differ). Final incremental build, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-046-*.log`.

Native disposable checks created Fixture duration, confirmed empty totals omitted and all three picker rows labelled No digital copy, added the known-duration opening (Duration: 2:03, 0/1 recorded available), then an untimed finale. Screenshot inspection confirmed Known duration: 2:03 (1/2 entries), 0/2 recorded available, both no-copy row labels and omitted unknown row duration. Back confirmed the matching browser summary. Fixture closed; no helper failure occurred. Native offline/permission/available styling, duplicate duration totals, all-unknown/overflow layout, multiple assets, large-library performance, resizing, VoiceOver/light-dark and real-audio/NAS/iPad acceptance remain pending. See MAC_AND_NAS_TESTING.

Next: **playlist cover collage and header/action visual polish**, reusing existing managed front artwork with deterministic distinct-album selection and an empty/no-cover fallback. Do not fetch, generate or edit covers automatically. Track-specific credits, multi-selection, Shuffle, queue editing/Play Next, internet lyrics, import release-ID association and destructive/device acceptance remain deferred.

## Previous resume — R7 playlist playback identity and guarded ordering

Delivered Release local app: **Music Library 0.45 (build 46)** at `build/Music Library 0.45.app`, versioned through `Packaging/MusicLibraryMac-Info.plist` and assembled by the existing script. Schema remains **17**. Development checks used disposable synthetic catalogues only; no normal-app launch, personal catalogue or source audio was used. No provider, retagging, source-file mutation, release archive or notarization was added.

Playlist row playback now selects the requested playlist-entry UUID, not the first matching track ID. New `PlaylistPlaybackPlan` retains each resolved entry ID until it finds the starting index, then supplies the existing controller queue tuples with titles/URLs/CUE bounds preserved. A skipped/unavailable or removed selected entry fails explicitly rather than falling back to another duplicate. Play Playlist still starts at the first resolved entry; existing unavailable-entry skipping and the audio preparation/controller remain unchanged. The resolver now requires an active playlist. Queue entries remain track-based after construction; broader queue editing/identity behavior is not added.

Earlier/Later now targets neighboring displayed entry UUIDs. A new MusicDatabase overload verifies active playlist, expected complete order and adjacency within its write transaction, swaps the two entries, normalizes positions and journals changed positions. This handles gaps left by catalogue-track deletion without deriving movement from stored position numbers. Stale/nonadjacent/wrong-playlist commands roll back without revision changes. Existing absolute-position callers remain compatible. Playlist row/ID readers propagate SQLite stepping failures instead of silently returning partial results. LibraryStore remains the mutation boundary. UI numbering/end controls follow displayed order, busy guards remain, and failed reorders expose inline Refresh Contents with retryable refresh errors.

Relevant files: `PlaylistPlaybackPlan.swift`, LibraryStore, SQLiteDatabase, shell/PlaylistDetail and `PlaylistOrganizationTests.swift`. Two new regressions cover selection of the second duplicate in a resolved queue, absent/empty selection, retained CUE bounds, real deletion-created gaps, duplicate-item movement, normalization, stale/nonadjacent/wrong-playlist rollback and deleted-playlist refusal. The pure playback test supplies synthetic URL values and never opens audio; it does not prove the integrated file resolver or engine. `swift test` passes **182 tests across 36 suites**; Release passes **179 across 35** (three DEBUG fixture checks differ). Final incremental build, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-045-*.log`.

Native disposable checks created Fixture order and added opening/adagio metadata entries, enabled Organize, inspected disabled first Earlier/last Later, moved adagio earlier and inspected a screenshot, then moved it later to restore original order. Count stayed 2 and boundary controls refreshed. The helper pipe closed after the first add; reselecting the same fixture recovered the connection and confirmed the saved entry, without an app crash or personal-app control. Fixture closed. Native stale/error/refresh races, gap cases, duplicate real-audio starts, unavailable selection/CUE/DSF and resize/accessibility/light-dark remain pending, along with prior NAS/iPad acceptance. See MAC_AND_NAS_TESTING.

Next: **catalogue-only track availability and playlist duration/cover polish**, preserving explicit unavailable states and partial-duration labels. Cover collage, track-specific credits, multi-selection, Shuffle, queue editing/Play Next, internet lyrics, import release-ID association and destructive/device acceptance remain deferred. Do not treat synthetic plan tests as audio acceptance.

## Previous resume — R7 in-place playlist Add Tracks

Delivered Release local app: **Music Library 0.44 (build 45)** at `build/Music Library 0.44.app`, versioned through `Packaging/MusicLibraryMac-Info.plist` and the existing packaging script. Schema remains **17**. Only disposable fixtures were used; the personal catalogue, normal app and source media were not opened. No provider lookup, media probing/movement/retagging, distribution archive or notarization was added.

Playlist detail now shows album title, explicitly labelled album artist and duration where recorded. Missing/soft-deleted album metadata is labelled Album not in active catalogue; unknown duration is omitted. Add Tracks opens a single-selection sheet in place, searching track title, album title or album artist across the full active catalogue independently of global Albums search. Rows include disc/track number and known duration. Cancel keeps contents; Add returns to the same playlist with its refreshed count. Duplicate additions remain permitted and are described explicitly. Hidden search selections cannot be submitted. This is a first picker slice, not multi-selection or complete playlist design.

New `TrackBrowseSummary` and one read-only MusicDatabase query join active album/disc/track metadata without touching assets or files. LibraryStore publishes the full track snapshot under its existing reload-generation guard. Detail builds its ID index once per body evaluation. Artist comes from the existing album summary, not a claimed track credit. The picker captures its playlist, entry UUID and attempted selection; busy state blocks repeat commands/dismissal, and attempted selection is locked for retry. `addTrack` now validates the active playlist and track/album within its transaction. An already-saved matching entry UUID succeeds without another revision; a UUID belonging to another selection is rejected. Existing callers generate new UUIDs by default. This prevents duplicate writes when a successful insert is followed by a refresh failure; deliberate reopened additions still create distinct entries.

Relevant files: `TrackBrowseSummary.swift`, `PlaylistTrackPicker.swift`, shell/PlaylistDetail, LibraryStore, SQLiteDatabase and playlist integration tests. The DEBUG navigation fixture now has three synthetic audio-free tracks in Album 240; its safety regression expects those metadata rows and the extra missing-audio health issue. `swift test` passes **180 tests across 35 suites**; Release passes **177 across 34** (three DEBUG checks differ). Final incremental build, Release package, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-044-*.log`. Packaging's first permission review timed out; the one allowed retry succeeded.

Native disposable checks inspected picker/detail screenshots, three matches and omitted unknown duration, title search/no-match, blocked hidden selection, Cancel leaving 0 entries, Add refreshing 1 entry, and reopening/adding the same track yielding 2 rows. AX setValue did not trigger picker filtering until normal typing; typing recovered without an app change. Fixture closed. Native album-artist search, busy/error/retry races, deleted targets, reorder/removal, large-library performance, resize, VoiceOver/light-dark and real-audio acceptance remain pending; integration checks are not audio proof. No personal app was controlled.

Next: **playlist entry-identity playback-start and stale/gapped reorder audit**, then catalogue-only track availability, cover collage/total duration and further playlist polish. Playback resolution/queue semantics were not changed here. Multi-select, Shuffle, queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs, NAS/destructive and iPad-device acceptance remain deferred; see BUILD_PLAN and MAC_AND_NAS_TESTING.

## Previous resume — R7 playlist browsing foundation

Delivered Release local app: **Music Library 0.43 (build 44)** at `build/Music Library 0.43.app`, versioned through `Packaging/MusicLibraryMac-Info.plist` and assembled with the existing packaging script. Schema remains **17**. Checks used disposable catalogues only; the personal Application Support catalogue, source audio and normal app were not opened. No provider, source retagging/movement, release archive or notarization was added.

Playlists now has name search, count-labelled rows, an explicit empty-playlist label and no-match/Clear Search recovery. Localized name sorting retains separate same-name IDs. Existing rename and recoverable playlist deletion remain in the row menu. Detail keeps the identity, entry count and controls above its empty state instead of overlaying them. Organize Tracks reveals existing Earlier/Later and entry removal; listening mode hides those controls. Removal confirms that only the playlist entry is removed, with catalogue tracks and files retained. Busy state blocks repeat mutation commands and shows Updating playlist; rows retain 32-point bottom spacing.

One read-only `MusicDatabase.playlistContents` query joins active playlists and existing tracks in stored order, preserves duplicate entries by item UUID and propagates invalid identifiers/SQLite stepping errors. LibraryStore publishes this map under the existing reload-generation guard alongside playlists. Counts and detail use that shared snapshot independently of global Albums search; the former unguarded detail-specific asynchronous reader is removed. Existing service mutation and playback/queue resolution semantics are unchanged. No SQL or direct persistence writes are introduced in SwiftUI. Selection clears when its playlist disappears and per-playlist local detail state uses stable identity.

Relevant files: `PlaylistBrowserView.swift`, shell/PlaylistDetail, LibraryStore, SQLiteDatabase and `PlaylistBrowseIntegrationTests.swift`. The new temporary SQLite integration covers duplicate item identities, read-only revision stability, search-independent contents, movement/removal of one duplicate, retained catalogue track and deletion/restoration refresh. `swift test` passes **179 tests across 35 suites**; `swift test -c release` passes **176 across 34** (three DEBUG fixture checks differ). Final incremental build, Release packaging, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-043-*.log`.

Native disposable checks inspected the empty browser, created Fixture Listening, confirmed 1 playlist/Empty playlist, opened its visible header/0 tracks/disabled Play/Organize controls and inspected a screenshot with the empty state below the header. Returning, unmatched search and Clear Search restored the row/count. The fixture was closed. Populated row appearance, native reorder/removal/cancellation, busy/error races, duplicate playback starts, long/same-name cases, resize, keyboard/VoiceOver and light/dark remain pending; integration coverage is not native playback proof. Earlier R5/R6 audio, NAS and iPad-device acceptance remains open. See `MAC_AND_NAS_TESTING.md`.

Next: **R7 richer playlist rows and in-place Add Tracks** using full-catalogue metadata/availability and existing artwork. Audit existing duplicate-entry playback-start resolution and absolute-position ordering with gaps/stale contents before extending organization; this foundation does not change them. Cover collage, duration/artist/album summaries and Shuffle remain planned, not delivered. Queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs and destructive acceptance remain deferred.

## Previous resume — R7 box-set browsing and organization

Delivered Release local app: **Music Library 0.42 (build 43)** at `build/Music Library 0.42.app`, versioned through `Packaging/MusicLibraryMac-Info.plist` and packaged with the existing script. Schema remains **17**. Development checks used disposable catalogues only; no personal catalogue/source media or normal-app launch was used. No source retagging/movement, provider, distribution archive or notarization was introduced.

Box Sets now has title/edition/full-location-path search, counts and member artwork or a box placeholder. Separate same-name IDs remain separate. Detail groups title, edition, inherited location and member count above ordered cover-led album rows. First-member art is explicitly labelled Member cover, not separate box artwork. Organize reveals Earlier/Later and Remove from Box controls; normal browsing stays uncluttered. The shared shell route retains box, scroll and Organize state across album Back. Disappearing box IDs clear the route. Member contents use the full active catalogue and shared ordered `boxAlbumIDs` index; the old asynchronous detail-specific reader is removed, avoiding stale target results and refresh gaps.

The new adjacent-member reorder overload validates displayed active order and adjacency atomically inside MusicDatabase, resolves the neighbor against all memberships including deleted albums, then uses the existing position writer. Stale/nonadjacent commands roll back without a revision change; deleted memberships stay restorable. Existing absolute-position callers retain behavior. The shared order reader now propagates SQLite stepping failures. LibraryStore remains the use-case boundary; no SQL or direct persistence mutation is in views. Reorder blocks repeat commands while working and offers Refresh Contents/error recovery.

Add Existing Album now searches title/artist against the full catalogue, independent of global Albums search, and excludes current members. Cross-box move confirmation remains. Add/Move and Remove capture their selected target/destination and block repeat submissions/cancellation while saving. Removal still requires a destination or explicit unknown, keeps those choices mutually exclusive and never deletes the album. Existing catalogue placement/deletion safeguards remain; box identity/location editing and dragging were not added.

Relevant new files: `BoxSetBrowseSummary.swift`, `BoxSetBrowserView.swift`, `BoxSetDetailView.swift`, domain and application organization tests. Two new tests cover title/edition/path search, separate IDs, stable membership resolution, deleted-member gaps, stale/nonadjacent rollback, revision invariants and restoration. `swift test` passes **178 tests across 34 suites**; Release passes **175 across 33** (three DEBUG fixture checks differ). Incremental build, Release package, plist/version/build, strict deep signature and whitespace checks passed. Logs: `/private/tmp/musiclibrary-042-*.log`.

Native synthetic checks at 980-point width inspected browser/header/placeholders/Organize, moved the second album earlier, opened it and Back with Organize/order retained, and confirmed full-catalogue Add search after global Albums search was limited to Album 013. Adding Album 014 raised count 12→13. Remove was disabled until explicit unknown placement; removal returned count to 12 and the removed album remained available. Box no-match/Clear Search passed. A temporary inactive helper connection recovered with AX refresh; fixture closed. Real member artwork, cross-box confirmation, failure/busy races, resize, keyboard/VoiceOver and light/dark remain pending, along with earlier R5/R6 audio, NAS and iPad-device acceptance. See `MAC_AND_NAS_TESTING.md`.

Next: **R7 playlist browsing/detail and in-place track organization**, retaining explicit queue/playback semantics. Queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs, destructive acceptance and other deferred scope remain unchanged.

## Previous resume — R7 hierarchical Locations

Delivered Release local app: **Music Library 0.41 (build 42)** at `build/Music Library 0.41.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`, packaged with the existing script. Schema remains **17**. Development checks use temporary catalogues only, never the personal Application Support catalogue or source media; the normal app is not launched. No tagging, file movement, network provider, release archive or notarization is introduced.

Locations now has full-path search and parent-first indented rows with standalone album, box-set and boxed-album counts. Opening a location presents identity, notes, exact-location counts, responsive ancestor breadcrumbs and child cards. Contents are split into standalone cover-led album rows and expandable box sets with members in saved order. Child contents are deliberately not rolled into a parent's totals, and unknown placement is not attributed to a location. All Locations returns to retained search. Album rows use the shell's existing retained route; returning from an album should preserve location/scroll/disclosure state. The live selected ID resolves against refreshed locations, and deletion clears a vanished selection.

New pure `LocationBrowseSummary` supplies full paths, sibling sort-order/name/ID ordering, parent-first traversal and defensive orphan/cycle visibility. `MusicDatabase.boxAlbumIDs` makes one read-only joined query for active box/album memberships per LibraryStore reload. The ordered map publishes under the existing reload-generation guard; counts use `catalogueAlbums`, independent of global album search. No detail-specific asynchronous results or SQL in views are added. Existing rename/move/delete sheets, self/descendant exclusion, transactional placement rules and occupied-location deletion refusal remain unchanged; management is available from rows and the header.

Relevant files: `LocationBrowseSummary.swift`, `LocationBrowserView.swift`, LibraryStore/SQLiteDatabase and shell integration. Three new domain/application checks cover ordering/full paths/same-name identities, orphan/cycle visibility, direct-vs-child/boxed separation, read-only membership ordering, search-independent counts, guarded moves/deletion, and deletion/restoration/removal refresh. `swift test` passes **176 tests across 32 suites**; `swift test -c release` passes **173 across 31** (three DEBUG fixture checks differ). Final UI-only polish reused unchanged behavior tests, then incremental build and Release packaging passed. Plist/version/build, deep strict signature and diff whitespace checks passed; logs use `/private/tmp/musiclibrary-041-*.log`.

Native disposable checks on 7 October inspected the 980-point layout, 228 standalone/one box/12 boxed counts, header/placeholder rows, visible collapsed box section, ordered expansion, standalone and boxed album → Back, retained box expansion, no-match and Clear Search. Visual review moved boxes above the long album list, compacted Manage Location and corrected singular counts. Nested-location creation was not confirmed: repeated helper stale-state errors blocked selection in the existing parent picker; Escape cancelled the first draft. The final temporary fixture may remain open with an unsaved child-location draft because the Quit action was also rejected. No personal app was controlled. Breadcrumb/child UI, resize, keyboard/VoiceOver, real artwork and light/dark remain pending; pure hierarchy tests are not visual proof. See the disposable checklist in `MAC_AND_NAS_TESTING.md`.

Next: **R7 box-set browsing and organization**, reusing ordered active contents, cover-led album navigation and existing placement safeguards; playlist organization follows. Large-library/NAS, VoiceOver/light-dark, real artwork and pending R5/R6 audio acceptance remain open. Queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs, destructive acceptance and iPad-device checks remain explicitly deferred.

## Previous resume — R7 contributor browsing and role navigation

Delivered release-configuration local app: **Music Library 0.40 (build 41)** at `build/Music Library 0.40.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No source media, personal catalogue or normal-app launch is used in development checks; no portrait/provider lookup, source retagging, new playback behavior, distribution archive or notarization is added.

Contributors now has a name/sort-name search combined with an available credit-role picker. Rows show initials, human-readable roles, sort name when different and unique active album counts. All Roles retains unused contributors with No Active Credits; role filters intentionally exclude them. No-match gives Clear Search and Role. Sorting uses sort name when available with deterministic ID tie-breaking; summaries preserve contributor IDs and do not merge similarly/same-named people.

The extracted detail page groups identity, sort name, roles and album count in a header, followed by a count-labelled role picker and cover-led album rows. Each row shows edition title, album artist, year where known and that contributor's roles for the album. Existing managed artwork/placeholder is reused. Album and track credits both contribute; an album appears once even with repeated tracks or multiple roles. Correct Shared Name reuses the existing editor and catalogue-wide scope warning with a captured contributor target. Opening an album retains the existing origin route; browser search/role and detail role live in shell bindings. Changing contributor clears its detail role, and disappearing role options clear after refresh.

`MusicDatabase.contributorAlbumRoles` makes one batched UNION read of active album and track contributor/album/role edges per LibraryStore reload. It excludes deleted albums, deduplicates role edges, propagates malformed IDs/SQLite failure and writes nothing. `ContributorBrowseSummary` derives unique album sets/role order and validates edges against the full active contributor/album snapshot. The shared reload generation guard publishes the new index alongside existing catalogue state. Global album search cannot narrow contributor counts. The old detail-specific asynchronous album reader is removed, avoiding its stale-contributor results and refresh gap. No schema change or SQL in views is introduced. Existing shared-name editing and its catalogue-wide scope warning remain unchanged.

Relevant new files: `ContributorBrowseSummary.swift`, `ContributorBrowserView.swift`, `ContributorDetailView.swift`, domain summary tests and application integration tests. Three new tests cover duplicate/orphan edges, role counts, separate same-name identities, combined name/sort-name/role search, unused records, read-only batched album+track query, search-independent counts, shared rename and deletion/restoration refresh. `swift test` passes **173 tests across 30 suites**; `swift test -c release` passes **170 across 29** (three DEBUG fixture tests differ). Final incremental build, package/plist/version/strict signature/whitespace checks accompany delivery; logs are `/private/tmp/musiclibrary-040-*.log`. Existing metadata deprecation warnings remain unrelated.

Native UI automation connected successfully to hardened fresh Debug fixtures on 7 October. At default 980-point width, synthetic header/placeholder rows, role picker/count, contributor → album → Back role retention, no-match and Clear Search and Role were inspected, including screenshots. The final fixture also verified the singular count, direct shared-name entry/scope warning and explicit save refreshing header/artist rows while retaining 240 unique albums. A temporary inactive connection recovered after AX refresh; no helper crash blocked this journey. Fixtures were closed. This is synthetic no-cover data, not a real-artwork/performance pass; multiple-role journeys, resize, VoiceOver/light-dark and R5/R6 audio acceptance remain pending. Use the 0.40 disposable checklist in `MAC_AND_NAS_TESTING.md`. No personal catalogue was launched.

Next: **R7 hierarchical location browsing**, with breadcrumb/full names, direct versus boxed album counts and retained placement guards. Box-set/playlist organization follows within R7. Queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs, NAS/destructive and iPad-device checks remain explicitly deferred.

## Previous resume — R6 line-timed lyrics

Delivered release-configuration local app: **Music Library 0.39 (build 40)** at `build/Music Library 0.39.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No personal catalogue/preferences/source media was opened or modified during development, no normal-app launch occurred, and no archive/notarization was added. No lyrics provider, catalogue mutation, source retagging or new audio engine is part of this slice.

Now Playing highlights the current line of supported saved LRC. Follow Playback optionally scrolls changed cues into view; disabling Follow does not stop highlighting or playback. Original LRC always exposes the complete saved text; malformed/unsupported/mixed documents show only original text with an explanatory caption. Versions remain selectable and the shared captured-track editor remains unchanged. Current rows use a chevron, weight and accent background, not color alone; scrolling respects Reduce Motion. Native focus/text-selection/scrolling/resize behavior is not claimed verified.

New pure `SynchronizedLyrics` accepts basic minute/second timestamps with 1–3 fractional digits, repeated stamps, same-time translations, standalone known metadata and one signed integer millisecond offset. Positive offset advances cues, negative delays; below-zero results clamp to zero and overflow rejects timing. Out-of-order cues are sorted, simultaneous text is grouped in original order and blank cues clear earlier words. Untimed nonblank lines, malformed/unknown tags or enhanced word-level timestamps reject timing for the whole document rather than dropping text. Original catalogue text is never rewritten. `IMPLEMENTATION_SPEC.md` records the exact supported subset and offset convention.

`NowPlayingLyricsModel` parses/caches timelines only after accepted generation/track checks and clears them with snapshots. Playback ticks do not re-read or reparse lyrics. Read-only `PlaybackController.lyricsTime` requires an active player, current resolved queue position and no loading. `LyricsPlaybackClock` subtracts selected CUE start from whole-file player time and returns nil outside start-inclusive/end-exclusive segment bounds. Pause retains the current position; backward/forward seeking is a stateless binary lookup. Existing whole-file transport/progress, CUE timers and playback lifecycle are unchanged; no lyric click-to-seek command or independent timer was added.

`swift test` passes **170 tests across 28 suites**; `swift test -c release` passes **167 across 27** (three existing DEBUG fixture checks differ). Five new domain tests cover parsing/metadata/fractions/repeated/grouped/blank cues, offsets/overflow, all-or-raw fallback, seek transitions and CUE bounds. One new application test covers cached versions/raw preservation/error clearing; existing stale-read and controller fixture tests now assert rejected timelines and nil restored/loading/Stop clocks. These use pure values, controlled callbacks and disposable catalogues/preferences, not actual audio. Final focused parser tests, incremental build, package and plist/version/strict signature/whitespace verification accompany delivery; logs are `/private/tmp/musiclibrary-039-*.log`. Existing metadata deprecation warnings remain unrelated.

Native Follow/Original/version/editor/modal/accessibility and real-audio CUE/DSF acceptance remain pending; the previously crashing helper was not retried and the personal app was not launched. Follow the 0.39 disposable checklist in `MAC_AND_NAS_TESTING.md`. Large-document/performance and integrated R5/R6 acceptance remain open.

Next: **R7 organization**, starting with contributor browsing/detail and role-filtered album navigation (BUILD_PLAN 12.12), while carrying pending native R5/R6 acceptance. Queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs, NAS/destructive and iPad-device checks remain explicitly deferred.

## Previous resume — R6 shared manual lyrics editor

Delivered release-configuration local app: **Music Library 0.38 (build 39)** at `build/Music Library 0.38.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No PlaybackController/audio engine changes, provider/network lookup, tag writes, personal catalogue/preferences/media access or normal-app launch are part of this slice. All development mutations use disposable fixtures; no release archive/notarization is added.

The shared Album/Now Playing editor now exposes Edit on each saved lyrics version. It loads that version's text/language/kind and updates the same UUID; source/provider provenance is retained and corrections become user-edited. New Lyrics intentionally starts another version. Save retains the draft UUID after errors, including LibraryStore reload failure following a committed database write, so retry does not create duplicate rows. Retry may still increment revision: this is row identity protection, not a promise of no-op transactions. Successful saves update the local list without another read and leave the saved draft visible; unchanged/blank Save is disabled. Track identity is immutable in the model, independent of later playback changes.

Busy guards reject repeat submissions, draft switching and saved-version deletion while an operation is pending; controls and sheet dismissal are disabled during work. Read failures show Retry instead of a false empty result. Save/delete failures preserve drafts and appear in a fixed bottom feedback area, along with success feedback, rather than below long scrolling lyrics. Close/New/Edit with a dirty draft asks Discard/Keep Editing. Delete requires explicit confirmation, stating that it removes catalogue text only and discards an unsaved draft for that version. Native confirmation, keyboard and nested-modal behavior remains acceptance work, not a claimed automated pass.

Persistence revalidates an active target track and the existing UUID's owner inside save transactions, rejecting cross-track replacement and missing/deleted tracks without revision changes. Lyrics reads now propagate SQLite stepping failure rather than returning partial/empty results. Existing LibraryStore write/reload and deletion APIs remain unchanged. The model is new `LyricsEditorModel.swift`; UI integration remains in `MusicLibraryMacApp.swift`. Five new isolated tests cover provenance/identity/language trimming, stable retry UUID, repeated-submit and switch guards, visible read/write/delete failures with draft retention, blank/mismatched targets, and transactional in-place edit/ownership/deleted-track rollback.

`swift test` passes **164 tests across 27 suites**; `swift test -c release` passes **161 across 26** (three existing DEBUG fixture tests differ). Incremental `swift build`, packaging, plist/version/strict signature and whitespace checks accompany delivery; results/logs are under `/private/tmp/musiclibrary-038-*.log`. The existing EmbeddedMetadataExtractor AVMetadataItem deprecation warning remains unrelated. Native UI and real-audio acceptance remain pending; the previously crashing helper was not retried and the personal app was not launched. Follow the 0.38 disposable checklist in `MAC_AND_NAS_TESTING.md`. Integrated R5 and full R6 acceptance remain open.

Next: timed LRC parsing/highlighting with tested seek/CUE semantics, while retaining raw text for invalid/unsupported timestamps and no internet provider. Queue editing/Play Next, import release-ID association, track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device checks remain explicitly deferred.

## Previous resume — R6 saved lyrics in Now Playing

Delivered release-configuration local app: **Music Library 0.37 (build 38)** at `build/Music Library 0.37.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. PlaybackController and audio engines are unchanged. All development reads/writes used disposable test catalogues; no personal catalogue, preferences or source audio was opened/modified, no normal-app launch occurred, and no distribution archive/notarization was added.

Now Playing adds Lyrics below the shared Queue, retaining the wide side-panel and compact stacked layouts. AnyLayout keeps the same child hierarchy across width changes instead of recreating the lyric/editor state in separate branches; native resize/modal retention still needs acceptance. Plain text and raw saved LRC timestamps are readable/selectable. Multiple saved entries expose a language/kind/version picker; numbered versions disambiguate repeated language/kind labels. Timed highlighting/autoscroll is not implemented and the LRC caption states this explicitly. Empty songs show No Lyrics Saved with an Add Lyrics action; instrumental songs show a neutral Instrumental Track/Lyrics Are Optional state, not a warning. No-current-track and missing/deleted-track states do not offer an invalid editor target. Read failures show Retry instead of pretending the song has no lyrics.

`MusicDatabase.track(id:)` reads active track metadata, including instrumental/work/movement/rating fields, without source resolution. `LibraryStore.nowPlayingLyrics` combines that metadata with the existing lyrics read service; neither changes revision nor schedules publication. `NowPlayingLyricsModel` clears previous state and rejects older generations, cancelled reads and response track/entry identity mismatches. The view independently gates rendering by currentTrackID and catalogue revision, including stale error states before a new task starts. Reads run on track/revision/retry changes, not the progress timer. No provider/network service, automatic save or tag-write behavior is added.

Add/Manage Lyrics presents the existing Mac editor inside Now Playing, bound to the track captured when opened. Playback can change without retargeting that editor's Save/Delete actions. Explicit saves use existing LibraryStore services and their revision reload refreshes the current panel. The existing editor itself is unchanged apart from module visibility needed for reuse: it supports manual add/delete; true in-place editing and better busy/error handling remain refinement work. Opening/closing the reader or picker never writes lyrics or changes playback.

Relevant files: new `NowPlayingLyricsModel.swift`, `NowPlayingLyricsView.swift`, `NowPlayingLyricsTests.swift`, active-track lookup and LibraryStore read use case, expanded-panel integration/version plist and checklist. `swift test` passes **159 tests across 26 suites**; `swift test -c release` passes **156 across 25** (three existing DEBUG fixture tests differ). Incremental build, packaging and plist/version/strict signature/whitespace checks accompany delivery; logs are under `/private/tmp/musiclibrary-037-*.log`. Four new controlled-reader/disposable persistence checks cover latest track/revision wins, stale errors, cancellation/current-error retry, mismatched identities, empty instrumental state, plain/LRC language/source preservation, full track decoding, unchanged revision and deleted/missing targets.

Native layout, picker, nested editor/save-target, modal/error, keyboard/light-dark and real-audio acceptance remain pending. The previously crashing automation helper was not retried and the personal app was not launched. Use the 0.37 disposable-media checklist in `MAC_AND_NAS_TESTING.md`; asset-free fixtures and unit tests do not prove live playback acceptance. Integrated R5 acceptance remains open.

Next: refine the shared manual lyrics editor with actual in-place edit, explicit save/delete busy/error handling and captured-target regressions, then timed LRC parsing/highlighting with tested seek/CUE semantics. Queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device checks remain deferred. Full R6 acceptance is not complete.

## Previous resume — R6 expanded player foundation

Delivered release-configuration local app: **Music Library 0.36 (build 37)** at `build/Music Library 0.36.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. This is presentation-only: no PlaybackController, persistence, catalogue schema or source-media behavior changed. Development validation did not launch the personal app, open its catalogue/media or modify its preferences. No distribution archive or notarization was added.

The mini-player now exposes Open Now Playing (expand arrows) directly in wide and compact layouts. Its sheet leads with large artwork, full selectable track title, artist/album identity, audio format or Preparing Playback/loading detail, shared progress and transport, and volume/shuffle/repeat/Stop controls. The existing loading percentage/estimate/finalizing feedback is retained. Artwork and album identity remain tied to currentTrackID and the cached queue/revision map, not browse selection. Missing artwork keeps the placeholder; missing/deleted album identities disable Open Album rather than guessing a target.

Queue content is extracted once and reused by the existing popover and expanded panel. Explicit row selection, current/loading indicator, actual order, availability gates, expected-ID validation, inline selection errors and current-index scrolling remain identical. Wide panels place Queue beside a 380-point playback card; compact panels stack the card and Queue inside a scrolling workspace. Close/Escape stays in a fixed header outside scrolling content. Opening/closing the panel never invokes play, pause or Stop, and no second controller/engine is created. The expand action closes mini-player popovers first.

Open Album closes Now Playing and uses the existing retained origin route. Audio Details presents the existing track-snapshot inspector inside the expanded panel, while the mini-player continues using the shell inspector callback; the expanded controls omit the duplicate metadata icon. Closing the panel clears its nested inspector selection so reopening cannot retain a stale modal. Playback errors are also displayed with Dismiss inside the panel; the shell's existing playback-alert behavior is unchanged and modal/error acceptance is pending. Lyrics are deliberately not exposed as a nonfunctional command in this first expanded-player slice.

Relevant files: `MusicLibraryMacApp.swift`, version plist and the R6 documentation/checklist. `swift test` passes **155 tests across 25 suites**; `swift test -c release` passes **152 across 24** (three existing DEBUG fixture tests differ). Final incremental build, packaging, plist/version/strict signature and whitespace checks accompany delivery; logs are under `/private/tmp/musiclibrary-036-*.log`. Existing queue/controller regressions are reused because no engine/domain behavior changed. Native compact/wide, queue interaction, artwork timing, nested Audio Details, error-modal behavior, keyboard/light-dark and real-audio acceptance remain unverified. The previously crashing automation helper was not retried and an asset-free fixture cannot establish audio acceptance. Follow the 0.36 disposable-media checklist in `MAC_AND_NAS_TESTING.md`; integrated R5 acceptance also remains open.

Next: existing manual/plain/LRC lyrics inside Now Playing, including an intentional instrumental/empty state and Mac edit entry, without internet providers or tag writes. Queue editing/Play Next, import release-ID association, track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device checks remain deferred. This checkpoint is not completion of all R6 acceptance.

## Previous resume — R6 explicit Queue selection

Delivered release-configuration local app: **Music Library 0.35 (build 36)** at `build/Music Library 0.35.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. Validation used disposable preferences and catalogues only; no personal catalogue, preferences or source audio was opened/rewritten, no normal-app launch occurred, and no distribution archive/notarization was added.

Queue rows now explicitly play the selected position from its beginning through the existing resolved playback pipeline (CUE segment start remains handled there). Selecting the current row restarts it. Selection changes only currentIndex, not queue order, repeat/shuffle state or original unshuffled items. Rows remain actionable while loading so a newer selection can supersede the previous request. Unresolved entries and active DSF cache maintenance disable selection. Controller validation checks both index/resolved item and the row's expected track identity before changing state; stale/invalid actions show an inline queue error. Actual source-open errors still use the existing playback alert. The popover stays open and follows the current-entry indicator, including loading state.

`PlaybackQueue.select` validates bounds and preserves preferences/duplicate positions. `PlaybackController.playQueueEntry` persists the selection then invokes existing beginLoading, generation guards, cue handling and preparation; it does not rebuild the queue or implement another engine. Restoration now tolerates duplicate resolved IDs rather than trapping on dictionary construction, retaining every queue position. The normal initializer continues using standard preferences, remote/Now Playing integration, preloading and the production loader. An internal composition boundary injects preferences and preparation and explicitly disables system integration/preloading for isolated tests. No new queue editing, Add to Queue or Play Next behavior was added.

Relevant files: `PlaybackQueue.swift`, `PlaybackController.swift`, the Queue popover in `MusicLibraryMacApp.swift`, two domain regressions and new `PlaybackQueueSelectionTests.swift`. `swift test` passes **155 tests across 25 suites**; `swift test -c release` passes **152 across 24**. Final incremental build, packaging and plist/version/strict signature/whitespace checks accompany delivery; logs are under `/private/tmp/musiclibrary-035-*.log`. The four new controller checks cover duplicate-safe restoration/no autoplay, persisted selection/preferences, invalid/stale/unresolved actions, same-track latest-generation progress/failure rejection, retry and Stop invalidation. They never prepare actual audio, register system media controls, preload source files or use standard preferences. Existing three DEBUG-only fixture tests account for the release-count difference.

Native compact/wide, keyboard, audio output, CUE/DSF and failure/relaunch acceptance remain pending. The previously crashing automation helper was not retried, and the personal app was not launched. Follow the 0.35 disposable-media checklist in `MAC_AND_NAS_TESTING.md`. The asset-free navigation fixture cannot prove these playback behaviors; isolated callback regressions are not an audible/visual pass. R5 integrated acceptance also remains open.

Next: expanded player presentation around the existing controller, reusing current-track identity, Queue and Audio Details, then existing manual/plain/LRC lyrics. Queue editing/Play Next, internet lyrics, import release-ID association, track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device checks remain deferred.

## Previous resume — R6 player artwork and album navigation

Delivered release-configuration local app: **Music Library 0.34 (build 35)** at `build/Music Library 0.34.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. Development checks used temporary catalogues only; no personal catalogue/source audio was opened or modified, no normal-app launch was performed, and no distribution archive/notarization was added.

The mini-player replaces the generic music icon with the current track's selected album cover and shows credited album artist plus album/edition title. Cover/title is a keyboard-accessible Open Album button. Identity is keyed by PlaybackController.currentTrackID, never the album being browsed or filtered search results. The existing loading title, spinner, progress and DSF feedback remain. Absent artwork uses the existing placeholder; missing/deleted album identities or lookup errors disable album navigation rather than guessing a target. Playback order, queue selection, conversion and engine semantics are unchanged.

`MusicDatabase.playbackAlbumIDs` performs catalogue-only identity reads in batches of at most 400 unique bound IDs, excludes deleted albums, checks cancellation between batches and rejects SQLite execution errors. LibraryStore exposes this read without reload, publication or source resolution. The player caches the returned map for its queue/revision request and joins existing full-catalogue artist and selected-artwork summaries. A request mismatch immediately hides the old identity, and cancelled/stale completions cannot republish it. The shared artwork image view renders only its loaded path and rejects cancelled reads, preventing an older cover response from overwriting a newer path. Reading selected artwork does not modify source files.

Clicking identity opens Album Detail inside the originating workspace without starting/restarting playback. Playlists and Locations now use the retained album-route container like the other destinations, with correct Back labels; hidden origin controls remain disabled. Sidebar changes retain their existing route-clearing behavior. The Queue popover remains deliberately read-only in this slice.

Relevant files: `SQLiteDatabase.swift`, `LibraryStore.swift`, `MusicLibraryMacApp.swift`, persistence/application identity regressions and the R6 manual checklist. `swift test` passes **149 tests across 24 suites**; `swift test -c release` passes **146 across 23** (three existing DEBUG fixture tests differ). Final incremental build, packaging and plist/version/strict signature/whitespace verification accompany delivery. Logs are under `/private/tmp/musiclibrary-034-*.log`. Temporary regressions cover multiple bind batches, same-title tracks from distinct albums, duplicate/missing IDs, unchanged revision, search independence, credited artist, absent cover paths and delete/restore. No test creates a live PlaybackController or probes personal media.

Native compact/wide, artwork timing, keyboard/appearance and cross-origin playback navigation acceptance remain pending. The previously crashing automation helper was not retried and the personal app was not launched. A navigation fixture without digital assets cannot prove these audio checks. Follow `MAC_AND_NAS_TESTING.md` using disposable audio/catalogue fixtures; integrated R5 acceptance also remains open.

Next: explicit Queue-entry selection preserving actual order, shuffle/repeat and latest-selection-wins loading through the existing resolved pipeline, with meaningful queue tests. Expanded player and lyrics follow. Queue editing/Play Next, import release-ID association, track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device checks remain deferred.

## Previous resume — R6 compact player and queue entry

Delivered release-configuration local app: **Music Library 0.33 (build 34)** at `build/Music Library 0.33.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No personal catalogue/source audio was opened or modified during development validation; no normal-app launch, distribution archive or notarization was performed.

The persistent mini-player now chooses a fitting wide row or compact two-row presentation. The compact top row retains title/loading identity, Previous/Play/Pause/Next, Queue and Playback Options; progress/seek and elapsed/duration occupy the full second row. Compact Playback Options contains volume, shuffle, repeat, metadata and Stop. The wide row keeps these controls directly available. Seek and volume have explicit accessibility labels. Existing DSF percentage/remaining-time/finalizing feedback, playback loading guards and audio engine paths are retained. Album Detail's existing bottom clearance is unchanged; the shell safe-area inset follows the player's new height.

Queue opens a read-only popover showing actual order, track count and current-entry indicator, scrolling to that index on opening or advancement. It reads already-resolved item titles by track identity, not array position or selected album; missing identities show Unavailable track and repeated IDs retain their positions. Opening Queue never resolves source files, starts playback, changes shuffle/repeat or writes catalogue data. Rows intentionally have no selection/reorder/add actions yet. The only PlaybackController addition is a read-only presentation property; no queue execution, persistence, conversion or engine semantics were changed.

Relevant files: `MusicLibraryMacApp.swift`, `PlaybackController.swift`, new `PlaybackQueuePresentation.swift` and its pure regression suite. `swift test` passes **147 Debug tests across 24 suites** and `swift test -c release` passes **144 across 23**, with the three existing DEBUG fixture tests accounting for the configuration difference. Incremental build, packaging, plist/version/strict signature and whitespace checks accompany delivery. Regressions cover shuffled order, duplicates, unresolved identities and empty queues without constructing a live controller or touching personal preferences/media. Validation logs are saved under `/private/tmp/musiclibrary-033-*.log`.

Native compact/wide, keyboard, light/dark and audio/DSF acceptance remains pending. This turn did not retry the previously crashing automation helper or launch a personal app. The navigation fixture has no playable assets and cannot prove audio acceptance. Use the new R6 checklist in `MAC_AND_NAS_TESTING.md` with disposable audio/catalogue data. The integrated R5 acceptance backlog also remains open; this first R6 slice does not declare either phase fully complete.

Next: current-track catalogue identity/cover and album navigation, followed by explicit queue-entry selection through the existing latest-selection-wins pipeline with queue tests. Expanded player and lyrics follow afterward. Queue editing/Play Next requires separate semantics/tests. Import-proposal release-ID association, track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device acceptance remain deferred.

## Previous resume — R5 album-origin attachment

Delivered release-configuration local app: **Music Library 0.32 (build 33)** at `build/Music Library 0.32.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No personal catalogue/source audio was opened or modified during development validation; no normal-app launch, distribution archive or notarization was performed. User acceptance of R5a is recorded historically, not acceptance of the newer R5 layouts.

Album Detail now exposes Attach Digital Files directly in its toolbar. `AlbumAttachmentEntryView` fixes the originating album as target, offers existing import batches and pending candidates, and reuses the complete pairing/acknowledgment/transaction workflow. Added and skipped proposals are excluded. The target is displayed, not editable; the save callback deliberately uses the originating album ID. Read-only compatibility evidence and acknowledgment still precede explicit Attach. Success refreshes Album Detail and offers Done back to that album, without adding another album or replacing existing metadata.

Scan Registered Folder explicitly opens the shared root picker, accepting an available registered root or a contained album folder. Its optional started-batch callback selects the new scan in this workspace; repeat startup clicks are blocked. New roots are not registered here. Scan progress/Cancel is visible; Read Metadata for New Files remains a separate user action, and no candidate is attached automatically. Closing preserves persisted scans and proposals for later Imports review. Switching batches clears prior candidates; canceled/stale reads cannot populate a different batch. Missing targets show an unavailable state. Matching review or separate-album creation explicitly routes to Imports; neither writes during navigation.

Relevant files: new `AlbumAttachmentEntryView.swift`, shared `ImportAttachmentReviewView.swift` locked-target option, `ImportAttachmentReview.swift` pending filter, `MusicLibraryMacApp.swift` album action/scan callback, and filter regression. `swift test` passes **145 tests across 23 suites**; `swift test -c release` passes **142 across 22** (three DEBUG fixture tests differ). Final build, packaging, plist/version/signature and whitespace checks accompany delivery. Existing disposable service tests retain read-only preview, exact-target acknowledgment, preserved metadata/credits, transaction mismatch/path protection, idempotent retry and empty-source-directory coverage. The new test excludes completed/skipped candidates while retaining both proposed and legacy approved rows. An initial Swift compiler assertion around a shadowed album-route variable was resolved by explicitly qualifying the state assignment; no caches or toolchain changes were needed.

Native UI/keyboard/appearance and live registered-folder scan acceptance remain pending because the automation helper previously crashed opening import review. No personal-app/permissions workaround was attempted. Use the expanded disposable checklist in `MAC_AND_NAS_TESTING.md`; the old `musiclibrary-navigation.f9ftLw` fixture does not contain this build. Synthetic fixtures must not be used to claim live NAS/provider acceptance.

Next: acceptance of the integrated R5 workflows, then **R6 responsive player and queue** (BUILD_PLAN.md 12.11), starting with compact player controls/queue entry while reusing PlaybackController rather than changing audio engines. R5 functional entry/review/attachment pieces are present, but full acceptance is not complete. Import-proposal release-ID association, track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device checks remain explicit deferred items.

## Previous resume — R5b inline file attachment

Delivered release-configuration local app: **Music Library 0.31 (build 32)** at `build/Music Library 0.31.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No personal catalogue or source audio was opened/modified during development checks; no normal-app launch, distribution archive or notarization was performed. Latest UI acceptance remains pending; user acceptance of R5a does not prove these subsequent layouts.

Link to Existing Album now expands a target picker and complete file-to-track pairing in the selected import candidate instead of opening a large attachment sheet. Search uses the full active catalogue independently of browse filters. Existing target titles/credits/edition/artwork remain unchanged; an empty target receives imported disc/track structure. Each source path is expandable. Explicit pairing acknowledgment is required before Attach Digital Files; compatible preview alone is not authority to save. A mismatch offers Review Matching (opens inline MusicBrainz) or Return to Add a Separate Album (closes linking, without saving). No Force Attach is provided.

Changing target/proposal/catalogue revision clears preview and acknowledgment, invalidates outstanding responses, and performs a new read-only check. `ImportAttachmentReview.canConfirm` also requires evidence for the exact proposal and target. Attach blocks workspace actions, shows inline errors and refreshes evidence before retry; Retry Preview is available for read errors. Existing LibraryStore/database transactions still revalidate proposal status, structure and root-relative path uniqueness. Success shows Linked/Open Album and advances to the next pending candidate; Back retains the batch. Cancel and target selection make no catalogue writes. Only one of lookup/linking is shown at a time; the field-review panel is hidden during linking.

Relevant files: new `ImportAttachmentReview.swift`, `ImportAttachmentReviewView.swift`, confirmation-gate tests, `ImportReviewWorkspace.swift`, `MusicLibraryMacApp.swift`, and an additional disposable service integration. The old attachment sheet is removed. `swift test` passes **144 tests across 23 suites**; `swift test -c release` passes **141 across 22** (three DEBUG fixture tests differ). Final build, packaging, plist/version/signature and whitespace checks accompany delivery. The new integration proves preview is read-only, explicit attachment adds no album, target metadata/credits remain preserved, retries add no revision, and the temporary source directory stays empty. Populating an empty album legitimately updates its modification time; the regression distinguishes that from metadata replacement. Existing persistence regressions cover matching tracks, mismatch rollback, path uniqueness and empty-target population.

Native visual/keyboard/appearance acceptance remains pending because the automation helper previously crashed when opening Import Review. No personal-app or permission workaround was attempted. See the expanded disposable attachment checklist in `MAC_AND_NAS_TESTING.md`; use a fresh fixture, not the historical `musiclibrary-navigation.f9ftLw` executable that may remain open. Automated source-safety/transaction checks are not a visual pass.

Next: **album-origin Attach Digital Files**, preselecting the intended target while preserving the same pairing/revalidation/acknowledgment contract. Resolve intended-target entry and batch/candidate selection without silently scanning or registering personal folders. Carry forward pending shared-lookup/field-review/provider/cover acceptance. Import-proposal release-ID association, structured track-specific credits/IDs, large-library performance, NAS/destructive and iPad-device checks remain deferred. Full R5 is not complete.

## Previous resume — R5b shared inline MusicBrainz lookup

Delivered release-configuration local app: **Music Library 0.30 (build 31)** at `build/Music Library 0.30.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No personal catalogue/source audio was opened or changed in development checks; no normal-app launch, distribution archive or notarization was performed. User acceptance of the preceding R5a workspace is recorded below; the latest field-review/shared-lookup visual checks are not implicitly accepted.

Find on MusicBrainz now expands within the selected pending import candidate instead of opening another sheet. Physical entry and digital review share `MusicBrainzReleaseLookupView` and its release-detail view. Both use Title / Artist, Barcode, Catalogue Number and Release URL modes, retaining typed input validation, trusted URL extraction, generation/cancellation guards, fixed provider origin and full-detail loading. Import uses a compact result picker to avoid a second sidebar, with Choose for Comparison instead of physical entry's Use Selected Release.

Choosing retains a comparison reference and full track titles through LibraryStore, then closes lookup and shows the existing unchecked inline field review. It never applies fields or creates an album. Failed detail/save stays available for retry; choosing blocks overlapping workspace actions. Closing lookup or changing candidates invalidates pending searches. Physical selection still fills its draft through an async callback without writing an album. Explicit Save Cover JPEG remains available in import lookup as a user-chosen copy, independent of managed-cover approval. The obsolete import-only lookup/comparison/export implementation and sheet bridge are removed; no scanner, SQL, schema or source-path semantics change.

Relevant files: renamed/shared `MusicBrainzReleaseLookupView.swift`, `ImportReviewWorkspace.swift`, `MusicLibraryMacApp.swift`, and strengthened `LibraryNavigationFixtureTests.swift`. `swift test` passes **142 tests across 22 suites**; `swift test -c release` passes **140 across 21** (DEBUG fixture tests differ). Final build, packaging, version/plist/signature and whitespace checks accompany delivery. The synthetic integration exercises all four lookup modes, saves/replaces the full selected release, verifies proposal fields and album count remain unchanged before explicit Apply/Add, and retains idempotent Add/retry and empty-source-directory checks. Existing parser/transport tests cover real query validation, rate limits, caching and exact API dispatch.

Native UI validation is still pending because fresh-fixture retries previously crashed the automation helper on opening Import Review. No permission changes or personal-app workaround was attempted. See `MAC_AND_NAS_TESTING.md` for shared-lookup/physical-entry regression steps on disposable data, plus live provider/cover export/replacement/keyboard/appearance checks. The synthetic provider returns one deterministic two-disc/three-track result; it is not live provider acceptance. The old fixture `musiclibrary-navigation.f9ftLw` may remain open and does not contain this build.

Next: **inline file-to-track attachment review**, then album-origin Attach Digital Files. Preserve compatibility/mismatch explanations, existing target metadata, transactional root-relative uniqueness and idempotent retry; never add Force Attach. Import-proposal release-ID association, structured track-specific credits/IDs, real-library performance, NAS/destructive and iPad-device acceptance remain explicitly deferred. Full R5 is not complete.

## Previous resume — R5b inline MusicBrainz field review

Delivered release-configuration local app: **Music Library 0.29 (build 30)** at `build/Music Library 0.29.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. No source audio or personal catalogue was opened or modified during this slice; no normal-app launch, distribution archive or notarization was performed. The user reports the preceding 0.28 import workspace works; record this as manual R5a acceptance, not evidence for every remaining provider/layout check.

MusicBrainz field approval is now embedded in the selected pending import candidate, replacing the second comparison sheet. Imported and selected values are shown together, all choices initially unchecked. Apply Selected Fields updates only the proposal through the existing service; Add New Album remains a separate explicit action. Track comparison expands inline, with track-title application unavailable for empty/mismatched counts. Cover choice remains opt-in managed-storage download, with an explanation for retry or continuing without cover. No SQL or media manipulation is added to the view.

`ImportMetadataReviewDraft` restricts choices to a matching pending proposal, masks invalid track choices, and disallows empty Apply. Workspace actions are blocked during Apply; failure retains choices and an inline error, while success clears choices and shows confirmation. Replacing the saved selection resets choices. Unsaved choices are intentionally not persisted across selecting another candidate. Lookup and file attachment still use their existing dialogs, and album-origin attachment is not implemented; this is a focused R5b field-review slice, not full R5 completion.

Relevant files: new `ImportMetadataReviewDraft.swift`, `ImportMetadataReviewView.swift`, draft tests, `ImportReviewWorkspace.swift`, `MusicLibraryMacApp.swift`, and fixture tests. The obsolete field-comparison sheet is removed. `swift test` passes **142 tests across 22 suites**; `swift test -c release` passes **140 across 21** (DEBUG fixtures differ). Final build, packaging, plist/version/signature and whitespace checks accompany delivery. Draft regressions protect explicit choices, wrong-proposal/completed/skipped rejection, empty/mismatched tracks and unchanged unchecked fields. Disposable service integration applies only title without creating an album, then verifies Add/retry remains idempotent and the temporary source directory stays empty.

The import-review fixture now includes one synthetic saved MusicBrainz selection on its Needs Review candidate, so inline field approval can be tested without network access. Its root remains empty/offline, with fake references only and no managed artwork store. See the expanded disposable acceptance checklist in `MAC_AND_NAS_TESTING.md`. Cover failure in this fixture must not be mistaken for live-provider artwork acceptance.

Automated native inspection remains blocked: retries with fresh isolated fixtures reached Albums and Imports but opening Review closed the native pipe; screenshot inspection also failed. Earlier diagnostic evidence identifies the automation helper crash. No further personal-app or permissions changes were attempted. The last retry fixture `musiclibrary-navigation.f9ftLw` may remain open. R5b native layout, keyboard/appearance, live-provider replacement and cover-recovery checks remain pending; user acceptance of R5a does not prove these new checks.

Next: integrate MusicBrainz lookup and file-to-track attachment into the selected review workspace, then add album-origin Attach Digital Files. Reuse existing explicit approval/pairing services, preserve target metadata and transactional compatibility/path uniqueness, and retain idempotent retry. Carry forward pending R4b provider/cover checks, import-proposal release-ID association, track-specific credits/IDs, real-library performance, NAS/destructive and iPad-device acceptance. Do not broaden those scopes silently.

## Previous resume — R5a selected-candidate import review

Delivered release-configuration local app: **Music Library 0.28 (build 29)** at `build/Music Library 0.28.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**. Source audio and the personal catalogue were not opened or changed during this slice; no normal-app launch, distribution archive or notarization was performed.

Import Review replaces the long proposal-card list with a selected-album workspace. Wide layouts have a candidate list beside the review; compact layouts use a candidate picker. All, Needs Review, Ready, Added and Skipped map to existing proposal states, with a committed album taking precedence. Ready never authorizes unattended import. Cover/identity/pressing summary and grouped tracks precede explicit Add New Album / Link to Existing Album / Skip controls. Raw tags, relative paths and grouping confidence sit inside Details; scan metrics, errors and file diagnostics remain in expandable Scan and File Details. No scanning, pairing, source-path or transaction semantics change.

Add and Skip advance to another pending candidate; Skipped offers Return to Review. Add offers Open Album, and Back returns to the mounted batch workspace. Per-batch category and selected candidate are device-local preferences with safe fallback when a candidate is absent or hidden. Saves and metadata reading block repeat actions; errors leave a candidate available for retry. Existing idempotent confirmation/attachment services are reused. MusicBrainz lookup, selected-field comparison and attachment still use their existing dialogs; this is the first R5 slice, not full R5 completion.

Relevant files: `ImportReviewPresentation.swift`, `ImportReviewWorkspace.swift`, `MusicLibraryMacApp.swift`, `LibraryNavigationFixture.swift`, `LibraryLaunchMode.swift`, fixture launcher, and presentation/fixture/startup regression tests. `swift test` passes **140 tests across 21 suites**; `swift test -c release` passes **138 across 20** (two DEBUG fixture tests differ). Final build, packaging, plist/version/signature and whitespace checks accompany delivery. Tests cover category mapping, selection recovery, pending advancement, explicit Skip/Return, idempotent Add, and absence of source-file writes.

The optional `Scripts/run-navigation-fixture.sh --import-review-fixture` variant seeds four candidates, one in each category, in a newly generated temporary catalogue. Its one registered root is empty and offline, with synthetic asset references only; background destinations remain disabled. Default navigation fixture still has no roots/assets. Release refuses fixture flags/identifiers, including the new flag, instead of opening live data.

Native acceptance remains blocked by the UI automation helper, not a verified app crash. Fresh fixture Albums/physical Find and Imports/batch list were readable, but Search and opening the batch lost the native pipe. Local diagnostic reports name `SkyComputerUseService`, with EXC_BREAKPOINT/SIGTRAP and an assertion/`Array.remove(at:)` stack during UI traversal. Do not infer a more precise cause or copy private crash logs into Git. Neither the new Review layout nor R4b Search/Save was visually verified. Fixtures `musiclibrary-navigation.B83Okr` and `musiclibrary-navigation.UnVTho` may remain open; do not inspect a quit fixture unless deliberately testing isolated relaunch. Earlier startup incidents below remain preserved.

Next: **R5b inline MusicBrainz comparison and attachment review**, then album-origin Attach Digital Files, preserving explicit field approval, pairing/mismatch explanations, transactional compatibility/path uniqueness, existing metadata and idempotent retry. Run the R5a disposable acceptance checklist when UI inspection works, and carry forward R4b live-provider/cover/replacement/keyboard/appearance checks. Import-proposal release-ID association, track-specific credits/IDs, R3 real-library performance, NAS/destructive and iPad-device acceptance remain explicit follow-ups.

## Previous resume — R4b optional physical tracks

This slice adds optional structured MusicBrainz disc/track creation. Delivered release-configuration local app: **Music Library 0.27 (build 28)** at `build/Music Library 0.27.app`, from `Packaging/MusicLibraryMac-Info.plist`. Schema remains **17**; source audio and the personal catalogue were not opened or changed by these development checks. No distribution archive/notarization or normal-app launch was performed.

Find and Review share grouped medium/track previews, preserving medium titles/formats, numeric ordering, original printed numbers and known millisecond durations. Missing track titles fall back to recording titles. Include track listing is off by default and requires complete media positions/counts, unique complete track positions and usable titles/durations. Pregap position zero is supported; partial/ambiguous listings, malformed pregaps and unsupported data-track content cannot be silently included. Missing durations remain unknown. Back retains inclusion; replacing/clearing a release resets it. Included media determine the locked disc count; manual/no-track entry remains valid.

`NewAlbumDisc`/`NewAlbumTrack` feed LibraryStore and the existing createAlbum transaction. Album, credits, placement, selected release ID/artwork and optional discs/tracks commit once; validation or a late insertion failure leaves no partial rows/revision. No digital assets are created. Track-specific credits/recording IDs are explicitly not imported in this slice. Album Detail now shows printed positions and uses one batched catalogue readiness query per content refresh for header/row Play controls, independent of the total catalogue track count. Physical-only, missing and offline tracks have no Play button; file verification remains explicit-playback-only.

Relevant files: `NewAlbumDisc.swift`, `MusicBrainzMetadataProvider.swift`, `LibraryStore.swift`, `SQLiteDatabase.swift`, `MusicBrainzTrackListingView.swift`, `MusicLibraryMacApp.swift`, and new structured-track/application-save/persistence regression tests. `swift test` passes **136 across 20 suites**; `swift test -c release` passes **135 across 19** (DEBUG fixture differs). Final `swift build`, standard packaging, plist/version/signature and whitespace checks pass. Existing AVMetadataItem deprecation remains unrelated. Tests use temporary fixtures and cover multi-disc/pregap/display numbers, missing/irregular fields, no assets/playback, reopen, a late SQL failure rolling back all rows, and mixed/missing/offline readiness without file probes.

The hardened Debug navigation fixture now injects deterministic synthetic two-disc metadata; Release/normal startup never uses this provider. Native inspection verified 240 synthetic albums and entry into Find with Synthetic input. Clicking Search lost the automation connection (`native pipe closed before response`); reconnect/reset also failed. The result, new Review layout and Save were not verified visually. Fixture `musiclibrary-navigation.FVpt4Z` may remain open; do not use its older executable for final-code checks. Retain previous startup incidents below. See the disposable acceptance procedure in `MAC_AND_NAS_TESTING.md`.

Next: finish R4b native/live-provider acceptance, especially include on/off saves, compact layout, replacement/reset, failed-cover retry/save-without-cover, keyboard/appearance. Then begin **R5 import review workspace and attachment from an album**. Import-proposal release-ID association, track-specific credits/IDs, R3 real-library performance, NAS/destructive and iPad-device acceptance remain explicit follow-ups. Full R4 is not yet declared complete.

## Previous resume — R4b release references and duplicates

Delivered release-configuration local app: **Music Library 0.26 (build 27)** at `build/Music Library 0.26.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. Source audio remains untouched; no distribution archive/notarization or personal-catalogue launch was performed.

Physical entry now saves the selected MusicBrainz release UUID in the existing external identifier model (`musicbrainz` / `release`) atomically with album, credits, placement and artwork. Saving without cover still retains the release reference; clearing release selection detaches it before Save. Album Detail offers a trusted MusicBrainz link with wording distinguishing the selected reference from locally edited metadata. Import-proposal creation does not yet persist this association; existing imports are not silently backfilled.

Schema **17** rebuilds `external_identifier` with owner-inclusive uniqueness and a provider/kind/value index. It preserves IDs/rows and catalogue revision while allowing separate albums to share a release ID. Malformed release IDs are rejected before database creation. The active-album ID map is loaded once per catalogue refresh and excludes deleted albums; no SwiftUI SQL, per-card probes or network duplicate checks. Older builds refuse schema 17; no in-place downgrade is provided, so retain a pre-upgrade recovery archive if rollback to an older app is needed.

Review shows explained duplicate suggestions, prioritizing exact release ID, then barcode/title/recorded artist, then catalogue number/title/artist. Leading-zero barcodes remain significant; title alone is insufficient. Open Existing confirms draft discard and writes nothing. Continue/Save with suggestions requires deliberate Add Separate Edition; changed suggestions reset that acknowledgement. Nothing merges or overwrites existing albums. Smaller collection/duplicate view components resolve SwiftUI type-checking limits without changing the existing toolbar workflow.

Relevant files: `SchemaMigrator.swift`, `SQLiteDatabase.swift`, `LibraryStore.swift`, `PhysicalAlbumDuplicates.swift`, `MusicLibraryMacApp.swift`, and the duplicate/migration tests. `swift test`: **128 tests across 18 suites**; `swift test -c release`: **127 across 17** (DEBUG-only fixture differs). Tests cover schema-16 preservation/idempotence, same-release separate albums, reload, malformed ID/transaction rollback, delete/restore, evidence priority, different artists and leading zeros. Final Debug build, packaging, plist/version/signature and whitespace checks pass. Existing AVMetadataItem deprecation remains unrelated.

Native checks used only the freshly generated hardened fixture `musiclibrary-navigation.dxdHjE`, then quit it. The new seeded first album exposes barcode `0077`/catalogue `FIXTURE-001` for repeatable duplicate acceptance. Review displayed evidence and blocked Continue until acknowledgement. Open Existing confirmed and retained 240 records; deliberate separate Save opened a new physical-only album and Back showed 241 records with both originals/copies visible. Layout was visually checked. Exact-ID link rendering and online selected-release saving were not exercised natively; automated persistence covers ID retention. Historical startup incidents below remain preserved.

Next: structured medium/track previews and optional atomic physical track creation (R4b), including multiple-disc positions/durations, no digital assets, and rollback tests. Carry forward online provider/cover-failure/release-replacement, keyboard/appearance, broad responsive, NAS/destructive and iPad-device acceptance from `MAC_AND_NAS_TESTING.md`; full R4 is not yet complete. Import-proposal release-ID association remains explicit follow-up scope. Locations browsing stays R7. User accepted 0.25 before requesting this slice.

## Previous resume — R4b lookup modes

Delivered local release-configuration app: **Music Library 0.25 (build 26)** at `build/Music Library 0.25.app`, versioned through `Packaging/MusicLibraryMac-Info.plist`. No distribution archive/notarization or personal-catalogue launch is part of this delivery.

Find has four modes: Title / Artist, Barcode, Catalogue Number (optional artist), and Release URL. Lookup stays user-triggered; Enter Manually remains available. Per-mode input survives switching, while old results/selection are cleared and pending searches cancelled/invalidated. Results and errors are generation/cancellation guarded; failed lookup is not presented as a successful zero-match search.

`MusicBrainzReleaseLookup` validates typed input, preserves leading-zero barcodes, and escapes quote/backslash literals before URL query encoding. Pasted links must be trusted MusicBrainz exact release URLs with UUIDs; artist/release-group links, arbitrary hosts, credentials, ports and malformed IDs are rejected. Only the extracted ID reaches the fixed HTTPS API; pasted addresses are never fetched. Search and detail caching use separate namespaces. The shared rate limiter now reserves slots before suspending so concurrent searches/details cannot reuse one slot. Existing timeout, search retries and provider policy are retained. No schema, source-media, external-ID persistence or track-creation changes.

Relevant code: `MusicBrainzReleaseLookup.swift`, `MusicBrainzMetadataProvider.swift`, `LibraryStore.swift`, `PhysicalAlbumMusicBrainzLookupView.swift`; regressions in `MusicBrainzReleaseLookupTests.swift`. Offline transport fixtures verify encoded queries, trusted origin, exact detail dispatch, caching and bounded timeout. Parser/query tests cover unsafe links, malformed IDs, leading zeros and Lucene escaping; concurrency coverage protects rate-limit slots. `swift test`: **125 tests across 16 suites**; `swift test -c release`: **124 across 15** (DEBUG-only navigation fixture differs). Final Debug build, packaging, plist/version/signature and whitespace checks pass. Existing AVMetadataItem deprecation remains.

Native validation used only a fresh hardened real-shell disposable fixture (`musiclibrary-navigation.VCEJNl`). Checked four-mode controls, barcode leading zeros, rejected untrusted URL, and 720-point lookup layout. R4a manual fallback, invalid-year error, blank added credit, Back-preserved review/copy fields, and physical-only save opening the resulting album passed. That fixture was quit; no personal-catalogue interaction occurred. The final small failed-search empty-state correction was compiled but not separately rechecked visually. Release artifact was not launched. Preserve earlier startup incidents below. User accepted 0.24 and requested this next slice; do not equate that with all planned acceptance.

Next: R4b external-ID provenance and evidence-based duplicate suggestions (review persistence architecture before migration), then structured medium/track previews and atomic optional physical track creation. First carry forward live-provider results, release replacement, cover-failure/retry, Cancel, keyboard/appearance and broader responsive acceptance from `MAC_AND_NAS_TESTING.md`. Full R4, real-library/NAS performance, destructive acceptance and iPad-device validation remain pending. Locations browsing remains R7.

## Previous resume — R4a physical-entry workspace

Delivered local release-configuration artifact: **Music Library 0.24 (build 25)** at `build/Music Library 0.24.app`. Canonical version is `Packaging/MusicLibraryMac-Info.plist`. This is a development delivery, not notarization/distribution.

Physical entry is now one resizable Find → Review → Your Copy workspace. Find retains current title/artist lookup and has a visible Enter Manually path. Back preserves search and draft state. Review holds identity/edition and credits; Your Copy holds location/box/Set location later, notes, rating and favourite. Cancel confirms meaningful draft changes. Switching releases confirms replacement and clears missing release fields rather than mixing pressings; non-album-artist credits and copy fields survive. Remote-cover download can be retried or explicitly disabled before saving. Create Location is immediate, guarded against duplicate clicks, and visibly labelled as surviving album cancellation.

`PhysicalAlbumEntryValidation` rejects invalid nonempty years (four ASCII digits, 1000…9999), normalizes blank default credit rows, rejects incomplete role/name overrides, and requires a named credit. Save shows progress and blocks duplicate submission. `LibraryStore.addAlbum` returns the committed album for detail navigation; post-commit refresh errors are reported separately to avoid inviting duplicate creation. Selected MusicBrainz detail responses are cancellation/selection guarded. No schema, source-media, background lookup, digital asset, or track-creation changes.

Relevant files: `MusicLibraryMacApp.swift`, `PhysicalAlbumMusicBrainzLookupView.swift`, `PhysicalAlbumEntryValidation.swift`, `LibraryStore.swift`, and `PhysicalAlbumEntryTests.swift`. `swift test`: **121 tests across 15 suites**. `swift test -c release`: **120 across 14** (navigation fixture remains DEBUG-only). `swift build` passes. Packaging/version/plist/signature/whitespace checks are recorded with this delivery. Existing AVMetadataItem deprecation remains unrelated.

Native UI acceptance is **pending**: the Mac was locked and UI automation could not inspect it. The current disposable fixture was launched with the hardened launcher at `/var/folders/r_/2bc_8v4j5rv59t4j5lfkts280000gp/T/musiclibrary-navigation.rtd6gd/Music Library Navigation Fixture.app`; it remains available for synthetic manual acceptance after unlock. No personal-catalogue launch or interaction was attempted this turn. The release artifact was not launched. Preserve the earlier incidents below; this statement does not erase them.

Next: run the R4a acceptance checklist in `MAC_AND_NAS_TESTING.md` on disposable data (manual save/open, Back preservation, Cancel, minimum size, online lookup and failed-cover recovery), then R4b barcode/catalogue/release-URL queries, external-ID provenance, duplicate suggestions and optional structured tracks. R4 is not fully complete. R3 real-library/NAS performance and destructive/device acceptance remain pending; Locations album browsing stays R7. The user accepted the preceding 32-point player spacing fix.

## Previous resume — R3 responsive browsing

The delivered release-configuration Mac artifact is **Music Library 0.23 (build 24)**, at `build/Music Library 0.23.app`; packaging, plist lint, version/build inspection, and strict deep signature verification pass.

Latest small fix: Album Detail reserves 32 points of bottom safe-area spacing inside its scroll view, separating visible tracks/content from the fixed mini-player. It retains the existing content padding and native scrolling; no track queries, import behaviour, playback, or catalogue data change. Debug/release tests, build, and packaging were checked; visual acceptance with the user's active player/32-track album remains pending. No app or personal catalogue was opened for this spacing-only fix. The fixture/startup incidents below are from the preceding slice.

R3 browse summaries use two batched catalogue queries, never per-card media probes or revision changes. Recorded artist, artwork, availability, media format, and named sources feed independent filters, sorting, and locally saved preferences. Physical-only albums remain “No digital copy.” Playback verifies files only when invoked. “This Mac” uses session-only measured local-volume data from authorized available roots, not publication scope; changed identities/lost access invalidate that cache, and offline/unknown roots remain selectable by name.

Search is debounced and generation-guarded, without unrelated catalogue/service reloads. Detail resolves against the separately cached full active catalogue. `RetainedBrowseWorkspace` keeps Albums or contributor/box/Settings origins mounted behind album detail; hidden controls are disabled and excluded from pointer/accessibility interaction. Back closes only the album route, retaining origin IDs/category and visible rows. Sidebar changes discard the route. Box-member titles are links; its editing toolbar is suppressed during album detail. Removed albums show an unavailable state with Back.

This slice adds `LibraryNavigationFixture.swift`, its startup-isolation regression, and `Scripts/run-navigation-fixture.sh`: the real shell/services over a newly generated temporary database with 240 synthetic albums, one contributor, shelf, and 12-member box. No roots/assets, live startup, or background publication/backup resolution. The launcher explicitly builds Debug and resolves its current binary before packaging with a separate app identifier. See `MAC_AND_NAS_TESTING.md` for the safe procedure. Existing static browse/physical-entry previews remain available.

Native synthetic checks passed: scrolled Contributor → album → Back retained visible rows and scrollbar position; Box → member → Back restored its toolbar; Settings Advanced → health album → Back retained category; sidebar changes discarded detail. Grid/list and long-title search worked at the 980-point minimum width, and wide list rendering was checked. Search survived sidebar changes, no-match recovery restored 240 rows, and final UI corrections were confirmed. Dead Add Album toolbar actions in Contributors/Settings are removed; counts correctly say “1 album.” Only Playback settings now inspects the DSF cache.

`swift test` passes **117 tests across 14 suites**; `swift test -c release` passes **116 across 13** (data fixture code/test are DEBUG-only). Debug build/launcher, script syntax, plist and whitespace checks pass. The existing `AVMetadataItem.stringValue` deprecation remains. Synthetic responsiveness is not an artwork-decoding/frame-time benchmark; large real-library/NAS performance, deletion-origin fallback, and destructive acceptance remain unverified.

Current validation incident: checking UI state after quitting the new fixture caused the UI reader to relaunch it without arguments, opening the normal personal catalogue. It was immediately quit without record interaction; normal startup effects were not audited. Do not claim this slice never opened the personal catalogue. `LibraryLaunchMode` now recognizes fixture bundle IDs without arguments; Release refuses fixture IDs/flags instead of opening live data. Three cross-configuration regressions cover relaunch, fail-closed behaviour, and normal startup selection. A deliberate native argument-free reopen confirmed 240 synthetic albums in a new process, then was quit. The two older fixture bundles created in this slice were updated with the hardened executable. Source audio was not modified through UI actions.

Validation incident: the initial fixture launch accidentally copied a stale executable from the historical build path and opened the normal personal-catalogue view. That exact fixture process was terminated without interacting with or editing records. Normal startup may have run migrations/access reconciliation; its automatic effects were not audited, so do not claim this run never opened the personal catalogue. Subsequent assembly used the resolved current binary, and its synthetic title/rows were verified before interaction. Both test instances were closed; the user's separate running app was left alone. No source-media modification was requested or performed through UI actions. Automated regression tests use disposable databases.

Next: R4a unified physical-entry workspace (BUILD_PLAN.md sections 12.8–12.9): Find/Review/Your Copy, preserved draft, one main sheet, manual fallback, explicit validation/progress, and open the saved album. Reuse existing services; add barcode/release-URL lookup and structured tracks only in their planned subsequent slices. R3 synthetic navigation/layout acceptance is complete, not all real-library performance acceptance. Carry those checks forward without claiming NAS endurance. Locations album browsing is R7; sidebar/presentation/relaunch scroll restoration is not implemented. No source-media or schema changes in this slice.

This is the operational handoff document for a new agent or developer. Read it first when resuming the project after context loss. It describes what is currently implemented, how to verify it, what must not be changed casually, and the exact next slice of work.

Do not treat a commit hash copied into a handoff as authoritative. Before changing code, run:

```bash
git status --short --branch
git log --oneline -5
git pull --ff-only
```

If the worktree is not clean, preserve and inspect those changes before starting new work. They may belong to the user or a previous agent.

## 1. Read these documents in this order

1. This file — current operational state and next task.
2. [IMPLEMENTATION_SPEC.md](IMPLEMENTATION_SPEC.md) — source-of-truth technical architecture, schema, invariants, algorithms, and test strategy.
3. [BUILD_PLAN.md](BUILD_PLAN.md) — product scope, rationale, roadmap, and user-facing acceptance goals.
4. The current source and tests listed in section 6.

When requirements conflict, use this precedence:

1. The user's latest explicit instruction.
2. `IMPLEMENTATION_SPEC.md` fixed decisions and invariants.
3. This handoff's current implementation status and next-slice requirements.
4. `BUILD_PLAN.md`.
5. Reasonable engineering judgment, documented in the next handoff update.

## 2. Project objective

Build a personal music library application beginning on macOS in SwiftUI. It catalogues physical CDs and digital music in one album profile, allows local lossless playback later, and will later have a read-only iPad companion. The Mac is always the only catalogue writer.

The application must remain a dependable personal catalogue before it becomes a scanner, player, network client, or AI tool. Protecting the user’s existing music files and catalogue data is more important than automating data entry.

## 3. Fixed product and architecture decisions

These are agreed decisions. Do not silently reverse them.

| Area | Decision |
|---|---|
| Writer | macOS is the sole catalogue writer. |
| Companions | iPad is the first read-only companion; Android is deferred. |
| Database | The live SQLite database stays local to the Mac. Never open its live file directly over SMB/NAS. |
| Publishing | Mac publishes consistent snapshots to the NAS manually and automatically after a debounced change and on orderly quit. |
| Read-only launch | Clients check the snapshot manifest modification date, then revision/schema/checksum before downloading a newer snapshot. |
| Audio on iPad | iPad uses a user-selected SMB root with its own local root mapping. Catalogue snapshot availability is independent of SMB audio availability. |
| CD ripping | Out of scope. Import pre-existing audio files only. |
| Album identity | One album profile is one pressing/edition, not an abstract release group. |
| Physical/digital | One profile can show `CD ✓` and `Digital ✓`. `hasCD` is stored; digital state is derived from assets. |
| Editions | Different pressings/remasters/regions are separate album profiles with an edition label plus structured fields. |
| Physical copies | Version 1 assumes at most one physical instance for each album profile. No physical-copy table. |
| Multi-disc vs. box | Multi-disc is one album with several discs. A box set groups separately named album profiles. |
| Box location | A member album inherits its box set's location and has no direct location while boxed. |
| Metadata safety | Import/matching never writes tags or renames files automatically. |
| AI | Future optional provider adapters. They must not couple the catalogue, scan, or playback core to one vendor. |

## 4. Development environment and access

Verified on the current Mac:

| Tool | Known state |
|---|---|
| macOS | 26.5.2, Apple silicon |
| Xcode | 26.6 (build 17F113) |
| Swift | 6.3.3 |
| Git | 2.50.1 |
| XcodeGen | Installed, but not currently used; this project is a Swift package. |
| Git remote | `origin` is `https://github.com/timetochilltoo/musiclibrary.git` |
| Git identity | `timetochilltoo <152804118+timetochilltoo@users.noreply.github.com>` |
| Git authentication | HTTPS Git push works via macOS Keychain / `osxkeychain`. GitHub CLI (`gh`) token was invalid when checked; do not require `gh`. |

Use normal Git commands. Do not print, extract, or store Keychain credentials. If a new environment cannot push, ask the user to authenticate Git/Keychain rather than inventing a token workflow.

The workspace may require an elevated normal build environment for SwiftPM because its caches and manifest sandbox are outside the workspace sandbox. This is expected; `swift test` has been verified successfully with the normal Xcode/SwiftPM environment.

## 5. Exact build, test, and Git workflow

From the repository root:

```bash
swift test
swift build
git diff --check
git status --short --branch
```

Before committing:

```bash
git add <only intended files>
git diff --cached --check
git commit -m "Clear imperative summary"
git push
```

Required quality gates for every functional slice:

1. `swift test` passes.
2. `git diff --check` and `git diff --cached --check` produce no whitespace errors.
3. New behaviour has focused unit or persistence tests.
4. Relevant documentation is updated: implementation status, current next slice, any changed invariant, and any newly resolved user decision.
5. Commit and push the completed tested slice unless the user explicitly asks not to.

Never use `git reset --hard`, force push, or delete the user’s Application Support database. Do not commit `.build`, Xcode derived data, user databases, SQLite WAL/SHM files, API keys, or local media.

## 6. Current repository layout

```text
BUILD_PLAN.md                    Product plan and delivery roadmap
IMPLEMENTATION_SPEC.md           Technical source of truth
HANDOFF.md                       This operational handoff
Package.swift                    SwiftPM package definition
project.yml                      Reproducible XcodeGen iPad project definition
MusicLibraryPad.xcodeproj/       Generated Xcode iPad project

Sources/
  MusicDomain/
    Identifiers.swift            UUID-backed typed IDs
    Album.swift                  Album draft/entity, validation, availability enums
    PhysicalCollection.swift     Locations and box-set domain types
  MusicPersistence/
    SchemaMigrator.swift         SQLite schema migrations 1 and 2
    SQLiteDatabase.swift         Actor-backed database operations
    Repositories.swift           Initial repository protocol
  MusicApplication/
    LibraryService.swift         Thin album service
    LibraryStore.swift           Main-actor observable store for the macOS app
  MusicUIComponents/
    AlbumRow.swift               Album list row and availability display
    AvailabilityBadge.swift      CD/Digital badge component
  MusicLibraryMac/
    MusicLibraryMacApp.swift     Current macOS SwiftUI shell and editor sheets
    PhysicalAlbumMusicBrainzLookupView.swift  Explicit MusicBrainz search and physical-album prefill sheet
  MusicReadOnlyClient/
    SnapshotClient.swift         Verified, atomic local snapshot-cache updater
    ReadOnlyCatalogue.swift      Codable snapshot payload and album search model
    SMBRootMappings.swift        Device-local published-root to SMB-root preferences
    SnapshotSourceStore.swift    Security-scoped selected snapshot-source preference
  MusicLibraryPadShell/
    PadLibraryView.swift         Portable read-only SwiftUI companion shell
    CompanionPlaybackController.swift  Device-local resolved-URL playback controller
  MusicLibraryPad/
    MusicLibraryPadApp.swift     iPad SwiftUI application composition root

Tests/
  MusicDomainTests/AlbumTests.swift
  MusicPersistenceTests/MusicDatabaseTests.swift
```

The package products are `MusicDomain`, `MusicPersistence`, `MusicApplication`, `MusicReadOnlyClient`, `MusicLibraryPadShell`, `MusicUIComponents`, and the `MusicLibraryMac` and `MusicLibraryPad` executables. SQLite is linked with the system `sqlite3` library; there are no third-party dependencies. The package declares macOS 15 and iOS 18 support. `MusicLibraryPad` is the SwiftUI iPad application composition target. Run `xcodegen generate` to reproduce `MusicLibraryPad.xcodeproj`; its Xcode targets build the shared read-only client and pad shell directly, rather than resolving the local Swift package. Automatic signing is configured, but a Development Team must be selected in Xcode for a physical device/archive.

## 7. Current implemented behaviour

### Database and domain

Implemented and tested:

- Strong UUID types for core entities such as albums, locations, box sets, tracks, and assets.
- `NewAlbum` validation: nonblank title, disc count at least one, valid years, rating range, and no direct physical location when no CD is marked.
- Album display title combining title and optional edition label.
- Derived digital availability state model: `none`, `complete`, `partial`, `offline`, and `broken`.
- SQLite migrations 1 through 7 with foreign keys, catalogue revision state, album, aliases, locations, box sets, discs, tracks, contributors, storage roots, digital assets, playlists, import batches/candidates/release proposals, and relink proposals.
- SQLite WAL mode and foreign-key enforcement on database open.
- Persist/create/query albums; search title, edition label, catalogue number, barcode, aliases, tracks, contributors, box names, and physical-location paths through the transactionally rebuilt FTS5 catalogue index, with the existing LIKE fallback retained for compatibility.
- Persist/create/list/rename/move/delete physical locations. Parent validation, self/descendant cycle protection, and deletion guards prevent orphaned albums, box sets, and child locations.
- Persist/create/list box sets.
- Add an existing album to a box set, clearing its direct location and ensuring CD availability.
- Create a new album directly in a box set atomically; failure to find the box rolls back album creation.
- Edit albums; browse, confirm moves into, remove from, and reorder box-set members.
- Distinguish standalone unknown physical location from boxed placement with `physical_location_unknown`.
- Catalogue-content persistence: ordered discs/tracks, aliases, contributors, album- and track-level contributor roles, and album artwork records with source provenance.
- Album detail displays and adds discs, tracks, aliases, album contributor credits, and track contributor credits.
- Tracks can be edited in persistence and safely removed from the UI; remaining tracks are renumbered transactionally. Album Detail exposes track-title editing, displays its contributor credits, and lets the user correct a contributor's shared display/sort name. Album title and edition corrections use the existing album editor. These are catalogue-only corrections; they never write source audio tags. Aliases can be removed from the UI.
- New user-selected artwork is copied into `Application Support/MusicLibrary/Artwork` before its managed path and source label are recorded. Selecting another front image switches the selected state transactionally; the source image is never modified. Existing path-only artwork records can now be migrated explicitly from Album Detail: the app verifies the source, copies it first, updates the same artwork row only after the copy succeeds, and removes the new managed copy if the database update fails. Missing or unreadable legacy sources leave the catalogue unchanged; originals are never modified or deleted.
- Storage roots persist a display name, last-known path, security-scoped bookmark data, volume identifier, availability state, and bookmark-refresh flag. Root access is checked without scanning files.
- The Settings UI lets the user choose a local/NAS folder, rename it, recheck access, or remove it when it has no digital assets. It labels roots as Available, Offline, or Permission required.
- The completed scanning workflow creates audit batches and audio-file candidates only. It recursively probes standard audio content types plus DSF, expands WAV+CUE into timed virtual tracks, skips hidden/package content, retains file-level errors, supports cancellation/retry, and recovers an interrupted scan as cancelled on relaunch. While scanning, Library Changes shows transient item/audio counts and the current relative path; persisted batch counts describe the completed recorded results. It never creates catalogue records or modifies audio files until the user explicitly reads metadata, approves a proposal, and confirms record creation.
- Embedded common tags and duration are read locally through AVFoundation, preserved with `embedded-tags` provenance, and grouped deterministically into release proposals. Review can directly create a new edition, open attachment review for an existing edition, or dismiss a proposal. Creation and attachment atomically record approval with the catalogue change; dismissal creates no catalogue records, changes no source files, and contacts no external service.
- Creating an edition directly from a proposal creates an album, ordered discs/tracks, and root-relative digital assets in one idempotent transaction. Attaching to an existing edition uses the same one-step transactional behavior. A repeated operation returns the already associated album. Library Health derives missing/offline/partial status from track assets and current root status, and flags any active album without selected front artwork; it never relocates or deletes a file.
- Local Mac playback resolves only available, authorized root-relative assets, verifies file existence, and uses normal shared AVFoundation output. Playing a track queues its disc; the persisted queue supports previous/next, repeat, shuffle, volume, pause, stop, and seek API. Missing/offline files fail locally without any catalogue mutation.
- Playlists use the existing ordered playlist tables. The UI supports playlist creation, listing/detail, and adding album tracks. Normal playback completion advances the resolved local queue; no queue failure changes catalogue data.
- Snapshot publication writes a revisioned sanitized JSON payload and writes the SHA-256-protected manifest last. Its current payload contains a format, schema version, catalogue revision, album rows with ID, edition/year/catalogue/CD/digital data, ordered discs/tracks, and root-relative digital-asset references. It contains no Mac bookmark or absolute path. The read-only client refuses malformed formats, unsupported newer schemas, unsafe names, stale revisions, and checksum failures; it atomically retains the last verified cache after any failure.
- Mac Settings now stores a security-scoped snapshot-destination bookmark, provides Publish Now, reports publication state, and waits five seconds after the final catalogue change before automatic publication. The publisher retains the current revision plus three prior revision payloads by default, writes the revision file before the manifest, and leaves the prior manifest untouched on a failed write.
- The Mac displays observed catalogue and last-published revisions. Reload schedules automatic publication only after a changed revision; scene background attempts a best-effort final publish without becoming a hard quit blocker.
- Publication status now includes a pending state. Automatic/background publication skips work when the current revision is already published; an unavailable destination becomes a deferred, retryable status rather than a catalogue error.
- Device-local SMB root mappings are persisted separately from published snapshot content. Replacing a mapping changes only the selected published-root ID.
- `MusicLibraryPadShell` supplies a read-only SwiftUI navigation view which shows whether the local verified snapshot cache exists, lists the device-local SMB mappings, and browses the verified payload as searchable album list/detail views. Album detail shows tracks and whether their first asset is mapped, unmapped, unavailable, or refused for an unsafe path. A device-local player exposes play/pause/stop only for an existing file under a mapped, available root. It persists a user-selected snapshot folder as a security-scoped bookmark, offers manual verified refresh, and provides user-selected SMB root add/replace/remove controls. It exposes no catalogue edit controls.
- `MusicLibraryPadApp` keeps all companion state under `Application Support/MusicLibraryPad`: `SnapshotCache`, `SMBRootMappings.json`, and `SnapshotSource.bookmark`. At launch it opens the last verified cache independently of the NAS and checks the selected source manifest modification date, non-blockingly indicating when a refresh is available.
- Increment catalogue revision once per successful high-level write operation.

### macOS UI

Implemented:

- Three-column SwiftUI navigation shell.
- Album browsing and local search.
- **Add Physical Album** is now the Albums toolbar's single manual-entry command. Its one-pass form captures complete structured edition fields, multiple contributor credits and roles, an explicit direct-location/box-set/unknown choice, inline creation of a hierarchical location, physical and catalogue notes, rating, and favourite state. Album creation, any new contributor identities, their role links, and optional box membership are one SQLite transaction and one revision. It creates no digital assets, so it is not playable until audio is attached later. Artwork and optional manual disc/track data remain Album Detail actions.
- Hierarchical location list with full paths, indentation, create/rename/move/delete actions, parent-cycle protection, and visible deletion explanations when child locations, albums, or box sets still reference a node.
- Box-set list and create-box-set form.
- Basic album detail view showing edition fields, CD status, and direct location or box/unknown state.
- Library Changes list/detail with live scan progress, cancellation, retry, clear completed-scan outcome, per-file error review, candidate paths/types, embedded tag values, grouped release proposals, confidence/provenance, explicit review controls, and an explicit create-catalogue-records confirmation.
- Settings shows calculated Library Health issues for missing, offline, and partial digital albums, plus albums with no selected front artwork.
- Album tracks have Play controls; a persistent Now Playing strip provides transport, Queue (shuffle/repeat), volume, and stop controls.
- Playlist navigation provides playlist creation, membership detail, and add-track actions.
- Error alerts and initial database-opening progress UI.

**Visual implementation checkpoint (13 August 2026):** the sidebar is now grouped into Library (Albums, Contributors, Playlists), Organize (Locations, Box Sets), Review (Library Changes), and Settings. Albums defaults to an adaptive artwork grid and can switch to a dense list; toolbar controls cover All Music / This Mac Only / NAS / iPad Music, title/newest/recent/rating sorting, and favourites-only filtering. Selected front-artwork paths are fetched in one persistence query and image decoding runs off the main actor. Album detail leads with a large artwork hero, edition/source/favourite badges, and Play/Shuffle actions, while catalogue fields remain progressively disclosed. The persistent MiniPlayer exposes seekable elapsed/duration progress, previous/play/next, visible shuffle/repeat states, volume, and stop. A pre-existing import-attention string-interpolation defect was also corrected. These changes preserve catalogue and source-media semantics. `swift build` and all 86 tests pass at this checkpoint; the next presentation slice is Library Changes, playlists, Settings, and Library Health.

**Review and organization presentation checkpoint (13 August 2026):** Library Changes root rows now carry explicit status icons/text, its detail begins with four compact scan metrics, and the primary combined action is labelled **Rescan and Review New Files**. Proposal review uses horizontal artwork/title/provenance/action cards; full embedded tag walls are collapsed under **Technical details**. Playlists now have a visual header, count, prominent whole-playlist action, and individual direct-play/reorder/remove rows with tooltips. Settings starts with Catalogue, Music Folders, and Library Health summary cards and uses icon-led publishing, export, folder, and health headings. Settings is rendered in the wide detail workspace instead of being squeezed into the middle navigation column. Section-specific empty states replace the former generic album message, and compact Library Changes rows keep status text with their file/error summary instead of wrapping a detached status column. These are presentation-only changes; the separate reconciliation-only Rescan remains available and no network lookup or catalogue mutation became automatic. The rebuilt app and all 86 tests pass.

**Mac visual-workstream exit verification (13 August 2026):** `swift build`, all 86 tests in 8 suites, `git diff --check`, the production packaging script, and the project-steward Git/GitHub/tool preflight pass. The packaged `/Users/patrickshi/Documents/Codex/Music Library/build/Music Library.app` was launched without scanning, publishing, or editing the user's catalogue. Real compact-window inspection covered Albums/MiniPlayer, Library Changes, Playlists, and Settings; it caught and corrected the Settings column placement, Library Changes status wrapping, and generic empty-detail wording. The final corrected production app was rebuilt at 00:44 local time. No source media or Application Support catalogue was modified by this validation.

**Visual design review (12 August 2026):** the next Mac presentation workstream is artwork-first, icon-led, and progressively disclosed. The approved direction keeps the existing three-column shell and catalogue/review safety semantics, while simplifying the visible surfaces: Albums gets an artwork grid/list toggle plus All Music / This Mac Only / NAS / iPad Music scope filters; album detail leads with artwork and concise badges, with raw tags/technical fields behind Files or Details disclosure; Library Changes uses artwork/title/provenance/action cards; MusicBrainz Lookup becomes a resizable candidate-and-comparison workspace with imported/remote artwork and track comparison; and the MiniPlayer becomes artwork-led with explicit source, shuffle/repeat selected states, queue, lyrics, and an expanded technical view. Use native symbols consistently, pair ambiguous/destructive symbols with labels/tooltips, and never rely on color alone for status. This is UI-only scope: it must not add automatic network lookup, source-file mutation, or client-side catalogue writes. The detailed workstream and visual acceptance checks are in [BUILD_PLAN.md](BUILD_PLAN.md).

Runtime database location on the Mac:

```text
~/Library/Application Support/MusicLibrary/MusicLibrary.sqlite
```

This database is user data. Do not remove it during development. If a destructive schema experiment is unavoidable, first make a recoverable copy and tell the user exactly what happened.

## 8. Current tests and verification baseline

The current debug/release validation baseline is recorded in the Current resume section above. Run `swift test` and `swift test -c release`; do not rely on this handoff alone.

Albums now expose **Move to Recently Deleted** in the Albums list context menu. Settings displays a **Recently Deleted** section and its Restore action. This uses the existing soft-delete records, preserves album relationships, and never deletes or changes source media files.

Settings also provides **Export Catalogue JSON…**, which uses the system Save dialog and writes only a portable catalogue JSON file to the user-selected destination. It never copies audio or changes catalogue data.

**Export Catalogue CSV…** writes a quoted, spreadsheet-friendly album-level export to a user-selected location. It includes identity, edition, release/country/catalogue fields and CD/digital availability; it never copies media.

The Mac Add/Edit Album forms now expose the agreed 1–5 catalogue rating and favourite flag; Album Detail displays both. These remain Mac-authored catalogue data, distinct from future device-local companion favourites.

`MusicDomainTests/AlbumTests.swift` verifies:

- Album title validation.
- Direct location requires CD availability.
- Edition label display formatting.
- Broken availability takes precedence.
- Complete assets produce complete availability.

`MusicPersistenceTests/MusicDatabaseTests.swift` verifies:

- Schema migration 6 and initial catalogue revision.
- Album persistence and revision increment.
- Box membership clears direct location while retaining CD availability.
- Location list and rename.
- Failed creation in a nonexistent box set rolls back the album and revision.
- Album editing preserves identity and revision semantics.
- Member moves, reordering, removal, and invalid removal rollback preserve placement rules.
- Ordered discs/tracks, aliases, contributor roles at both album and track levels, selected artwork provenance, and safe content removal persist correctly.
- Storage-root bookmark round-trip, offline state retention, rename/removal, and revision behaviour.
- Import Inbox batch/candidate persistence and proof that scanning does not mutate albums or catalogue revision.
- Metadata-proposal persistence, approval state, and proof that review does not create catalogue records or alter catalogue revision.
- Idempotent approved-proposal confirmation and offline-root Library Health derivation.
- Explicit individual relink application: updates only the catalogue-relative path, consumes the reviewed proposal, and increments the catalogue revision.
- Queue ordering/repeat and Codable state restoration.
- Playlist ordered membership persistence.
- Safe-cleanup preview/removal boundaries and single-revision behavior.
- Typed catalogue reset rejection plus registered-root preservation.

`MusicApplicationTests/ImportScannerTests.swift` verifies content-type audio discovery, hidden-file exclusion, cancellation before enumeration, Unicode/multi-disc proposal grouping, manifest-last publication, bounded snapshot retention, verified master-archive creation, and daily master-backup retention. `CompleteCatalogueArchiveTests.swift` verifies database-plus-artwork archive creation, staging, exact recorded artwork-path mapping, and checksum failure after tampering.

`MusicReadOnlyClientTests/SnapshotClientTests.swift` verifies verified snapshot replacement, checksum-failure fallback to the prior local cache, device-local SMB mapping replacement semantics, snapshot-source bookmark persistence/clear behavior, verified-payload Unicode/search decoding, root-relative asset resolution (including unmapped, unavailable, and traversal-path refusal states), selection of a playable URL only from a mapped available asset, and manifest-date refresh indication without cache mutation.

There are no UI automation or visual snapshot tests yet. Building via `swift test` compiles the macOS executable, but does not exercise a real UI session. Add targeted tests before making core data behaviour more complex.

## 9. Important implementation details and limitations

### Persistence actor

`MusicDatabase` is an actor. Keep SQLite access inside it. Do not pass raw SQLite pointers, statements, or mutable database state into views or other modules.

`SQLiteHandle` is intentionally an internal `@unchecked Sendable` wrapper so the actor can own and close the SQLite handle under Swift 6 concurrency checking. Do not broaden this escape hatch beyond the persistence internals.

### Application state

`LibraryStore` is `@MainActor` and owns one `MusicDatabase` actor. It creates/migrates the Application Support database on app start, loads albums/locations/box sets, and refreshes after a successful write.

Views must call store use cases; they must not compose SQL or open databases directly.

### Search

Catalogue search now uses the existing FTS5 table as a local index over album titles, edition labels, catalogue numbers, barcodes, aliases, track titles, album/track contributor names, box-set names, and direct/inherited physical-location paths. The index is rebuilt transactionally during migration and after each successful catalogue revision; a normalized phrase-prefix query is combined with the legacy `LIKE ... COLLATE NOCASE` predicates for compatibility. Search remains local/offline and preserves original display text. The current rebuild strategy favors correctness; a future large-library optimization can replace full rebuilds with incremental triggers.

### Locations

Locations are stored as parent links and rendered as a hierarchy with full paths. The Mac UI supports create, rename, move, and delete. A move validates that the target exists and rejects self/descendant cycles. Deletion is guarded when the node has children or is referenced by an album or box set; the user must move those records first. Album and box editors display the full hierarchy path so similarly named shelves remain distinguishable.

### Box sets

Creating a new album inside a selected box set is atomic. Box detail lists ordered members, supports explicit confirmed moves, safe removal, and reordering.

Schema version 2 adds `physical_location_unknown`. Schema version 3 adds `storage_root.bookmark_needs_refresh`. A boxed album has no direct location and this flag is false; a standalone CD with an unknown location has this flag true. Preserve this distinction and add future changes through migrations.

### Album detail and editing

Album edits and box membership workflows are available. Album detail supports manual content entry, alias removal, track removal, track-level credit creation/removal/editing, disc reorder/removal, and front-artwork selection. Disc removal requires confirmation and removes only its catalogue tracks; it cannot bypass a protected digital asset and never removes a source file. Its Edit Track sheet corrects title, display position, duration, work, movement number/name, and instrumental state; it is explicitly catalogue-only and never rewrites audio tags. Removing a credit preserves its contributor record for other credits; editing a contributor name changes the shared catalogue person everywhere it is credited, while **Edit credited name** changes only that album or track credit. That sheet also edits the credit's role; a role change keeps the contributor and displayed name but appends the credit to the selected role's ordered list.
Album-detail track and disc removal now require explicit confirmation, and removal/reorder actions surface failures through the app error alert rather than silently ignoring them.
The add-disc, add-track, add-alias, add-credit, and add-to-playlist actions use the same rule: on failure they keep the current UI open where applicable and surface the error.
Selecting a music folder for a new storage root also surfaces authorization/addition failures through the shared app alert.
Creating a playlist, renaming a storage root, and starting an import scan now follow the same visible-error rule. Import Inbox retry, embedded-metadata analysis, proposal approval/dismissal, final catalogue-record creation, and detail reloads do too; the view reloads or dismisses only after a successful action, and a failed reload retains previously displayed candidates/proposals.
Selecting a snapshot/NAS destination follows the same visible-error rule. Contributor and album-detail reads, box-placement reads, and local playback setup also report failures instead of quietly displaying incomplete information or doing nothing.
The macOS sidebar includes a Contributors section, backed by a deterministic name/sort-name query and local name/sort-name search. Selecting a contributor lists all active albums where they hold either an album or track credit; selecting one of those rows opens its normal album detail. Contributor corrections remain available through existing album/track credit editing.
Settings now includes **Recent Catalogue Activity**. `MusicDatabase.incrementRevision()` records one catalogue-revision marker in the same transaction as every successful catalogue revision. Album edits, track edits, artwork add/migrate operations, playlist name/lifecycle edits, playlist membership/reordering, and album-alias add/remove operations additionally record one `edit_event` row per changed field with the entity, field name, old value, new value, and source. The Settings view renders field diffs as `old → new` beside their revision and time; older operations remain marker-only. This is an audit history, not undo/replay, and it does not reconstruct activity that predates the current database rows. Field rows reuse schema version 16 and the marker's strictly increasing millisecond timestamp, so the read-only snapshot schema remains compatible.

### Digital media

Storage-root authorization, Import Inbox scanning, embedded common-tag proposal review, confirmed digital assets, basic Library Health, local Mac playback, playlists, and explicit SHA-256 duplicate diagnostics are implemented. Fingerprint verification is user-triggered. A stored relink proposal can be applied only after a Mac confirmation: it changes the catalogue's root-relative path and removes the proposal; it never moves, renames, or otherwise changes an audio file. A missing-file rescan review can now create that proposal through **Choose Replacement File…**: the selected regular audio/DSF file must be inside the asset's same available registered root, and its derived relative path is saved for Settings review without changing the live asset path. `PlaybackController` now turns failed resume/previous/next AVFoundation opens into a stopped **Playback unavailable** state and the Mac shell presents its local error alert; it does not mutate catalogue data or silently retain a playing state. It now registers standard macOS media-key/Now Playing controls and displays the source container plus decoded runtime sample rate and channel count in the playback bar; it does not claim an original bit depth or actual DAC output format that `AVAudioPlayer` cannot prove.

### Read-only companion foundation

`SnapshotClient` reads a published directory supplied by its host, verifies its JSON manifest and payload checksum, and maintains a local cache. `localCatalogue()` validates the cached payload checksum again before decoding it. `SnapshotSourceStore` persists a security-scoped selected source, and `SMBRootMappingStore` remains a separate device-local JSON preference store. `ReadOnlyDigitalAsset.resolve(using:)` only joins a safe relative path to a matching device-local mapped root; it refuses absolute/traversal paths and never falls back to a Mac path. `CompanionPlaybackController` checks for a resolved mapped URL and local file existence before using `AVAudioPlayer`; its transport state is device-local and it never mutates catalogue/mapping data. `MusicLibraryPadApp` is the SwiftUI composition target. `PadLibraryView` checks a selected manifest's modification date at launch and whenever its scene becomes active, displays a non-blocking update-available indicator, shows when the local verified cache was last refreshed, and retains the existing cache until an explicit refresh. Run `xcodegen generate`, open `MusicLibraryPad.xcodeproj`, select a Development Team, then build the `MusicLibraryPad` scheme. An unsigned iOS Simulator build was verified with `xcodebuild` on 22 July 2026.

`CompanionPreferenceStore` writes `CompanionPreferences.json` under iPad Application Support. It holds published album IDs starred by the user plus up to 20 recently played album IDs in newest-first order, album playback-start counts, and elapsed seconds keyed by published track ID. The iPad album detail toggles favourites, album rows show a star and local play count, a **Favourites only** filter narrows local browsing, and starting playback of a different album's track records that album and increments its count. This is a local playback-start count, not proof that an album was listened to fully. The history respects the current search/favourites filter and has a local **Clear** action; clearing it leaves favourites and counts unchanged. Pausing or switching away from a track stores its current elapsed seconds, and the iPad scene also stores the active track position when leaving the active state. Replaying that same mapped track restores it unless it is within three seconds of the track end. This data is intentionally outside the verified snapshot cache and Mac master: it is never published, uploaded, merged, or treated as catalogue data. Snapshot refresh preserves it; IDs that are absent from a newer snapshot simply do not appear until/if that album returns. It is not yet per-track history, a shared play count, or cross-device resume.

`Scripts/package-mac-app.sh` produces a sequentially versioned, locally ad-hoc-signed release app (currently `build/Music Library 0.10.app`); its committed bundle metadata is in `Packaging/MusicLibraryMac-Info.plist`. The stable installed copy is `/Applications/Music Library.app`. This is suitable for local launch on this Mac, not public distribution or notarization. `MAC_AND_NAS_TESTING.md` is the step-by-step Mac/NAS/iPad real-world acceptance guide. It isolates destructive/corrupt-snapshot checks to a disposable copy and states the expected safe outcomes.

`USER_TEST_FEEDBACK.md` records the 26 July first Mac/NAS smoke-test findings and follow-up checks. The import fallback now safely interprets conventional `Artist/Album [Disc 1]/01 Track.flac` paths when tags are missing; it takes effect only when metadata is read for a future import proposal and never rewrites existing catalogue records or source files. The Mac player now reorders the actual playback items when shuffle is enabled, visibly labels that state, and rehydrates reachable saved queue tracks after relaunch without autoplaying. The MusicBrainz lookup sheet's earlier clipped-layout issue is repaired; proposal rows now use a three-column artwork, metadata, and actions layout.

Settings → Recently Deleted now also exposes **Permanently Remove…** for a soft-deleted album. It requires a confirmation, removes its catalogue tracks and registered asset paths so a corrected re-import can use those paths, and does not delete or alter any source media file. It refuses records still owned by a box set or referenced from a playlist.

`PlaybackController` now best-effort preloads one next queued file on a dedicated background queue while the current track plays. It never reads or caches a whole music folder; it reuses a prepared `AVAudioPlayer` only when the queue has not changed, otherwise it discards it and safely falls back to opening the selected file. This is intended to reduce SMB next-track startup delay and needs real NAS measurement.

**DSF playback decision and implementation (28 July 2026):** DSF is explicitly recognised by import scanning even when macOS does not identify it as a standard audio UTI. `DSFMetadataReader` reads the DSF header (one-bit stream properties) and optional trailing ID3v2 tags. Mac playback preserves the original DSF and uses `DSFPCMTranscoder` to create a private Cache-directory 24-bit PCM WAV at a high PCM rate (normally 176.4 kHz); the derived cache may be deleted/recreated at any time and source DSF is never changed. DSF preparation can be noticeably slower than ordinary playback on a first play because conversion is local and intentional. Native DSD/DoP output is **not** implemented: it is a future hardware-specific feature that must enumerate and verify the active DAC/driver/output-path capability instead of claiming bit-perfect output from the source extension alone.

The iPad library view has a **This iPad** section with counts for favourites, recently played albums, albums with local play counts, and saved track positions. Its explanatory text makes the ownership boundary visible: these preference and activity values remain only on that iPad and are never sent to the Mac catalogue.

The iPad toolbar also provides **Local data → Clear Local Playback Activity…** with a destructive confirmation. It clears Recently Played, local playback-start counts, and saved resume positions on that iPad only. It deliberately retains favourites, the verified snapshot cache, source choice, and SMB mappings.

**Local data → Clear Local Favourites…** is a separate destructive confirmed action. It removes only the iPad's starred album IDs and turns off the Favourites-only filter; it retains local playback activity, snapshots, source choice, and SMB mappings.

When local Recently Played albums are visible in the iPad catalogue, they appear first under **Recently played**. The remaining matching records appear under **All albums**, so the same album is not immediately duplicated; both slices obey the active search and Favourites-only filter.

## 10. Non-negotiable invariants to preserve

Enforce these with transactions, validation, constraints, and tests where possible:

1. An album belongs to zero or one box set.
2. A boxed album has CD availability and no direct physical location.
3. A standalone CD album has a direct location or an explicit unknown-location state.
4. A box set always has a location.
5. Box positions are unique within a box; disc and track positions are unique within their parent.
6. A digital asset belongs to one track in version 1.
7. Digital availability is derived; never add a stale stored `hasDigital` Boolean.
8. A failed import/box assignment/write operation must not leave partial catalogue changes.
9. Catalogue revision increments once per committed user operation, never per individual SQL statement.
10. Metadata imports do not rewrite original audio files.
11. Soft-deleted records must be excluded from normal search but retain restoration relationships when deletion is implemented.
12. Companion clients never upload catalogue edits.

If an invariant needs to change, stop and document the proposed migration and user-facing impact before implementing it.

## 11. Current recovery and backup workflow; next safe slice

The Mac now persists the latest publication failure, shows it in Settings after relaunch, and changes the manual action to Retry Publish. Settings also provides a safe Library Health recheck: it refreshes root authorization and, for reachable authorized roots, checks each stored relative path to mark an asset available or missing. This never modifies media files or stored paths, and availability refreshes do not increment catalogue revision.
Each Library Health issue has a **Show Album** action, which changes the Mac shell to Albums and selects the affected record; the health list is therefore a repair starting point rather than a dead-end report. Missing-front-artwork rows use a dedicated photo warning and direct the user to the Album Detail artwork picker; deleted albums are excluded. Rows sort case-insensitively by album title, then by repair priority (missing file, offline, partial, duplicate, missing artwork), with album ID as a final stable tie-breaker.
The Mac Settings view always shows a **Library Health** section. When no current repair items are detected, it displays an explicit green confirmation instead of hiding the section; this does not claim that an unscanned/offline folder is healthy beyond the last check.
Settings also has an **Import Inbox Attention** section for batches that failed, were cancelled, or recorded file-level scan errors. **Review Import** changes the sidebar to Import Inbox and selects the exact batch, where existing retry/review controls remain explicit; it never retries, discards, or changes candidates automatically.
The Settings **No music folders** empty state is now contained inside the Music Folders section. It no longer overlays the full Settings view, so snapshot setup, backup/restore, export, Library Health, Import Inbox Attention, and activity history remain available before a storage root is configured.
Health-panel actions (recheck, fingerprint verification, root access/removal, relink apply/discard, and manual publishing) surface an app error alert if they fail; they do not silently absorb an error.
**Metadata correction decision (23 July 2026):** Japanese CD rip tags may legitimately be correct for a Japanese pressing but unsuitable for this user's preferred catalogue display. The Mac catalogue must support corrections to album title, track title, and contributor names without writing into source audio files. File tag write-back is deferred and, if added, must be opt-in with a field-by-field preview and recoverable backup.
**Companion preference decision (23 July 2026):** iPad/read-only clients may maintain device-local favourites, recent-play history, play counts, and resume positions. They do not change or sync into the Mac catalogue in version 1; shared playlists remain Mac-authored and companion read-only.
**Physical location decision (23 July 2026):** a CD-bearing album may intentionally have an unknown physical location. Use the explicit `locationUnknown` state and display “Unknown location”; do not overload an empty field, which would be ambiguous with a digital-only album or incomplete entry.
**Rating decision (23 July 2026):** catalogue ratings use a shared 1–5 star scale for albums and tracks. Deliver album ratings first; use the same scale for tracks when that UI is added. Ratings are Mac-authored/published catalogue data, unlike device-local companion favourites and play history.
Schema 10 now delivers the track half of that decision: each track has an optional 1–5 rating, editable in the catalogue-only Edit Track sheet and displayed beside its title. The sanitized read-only snapshot track payload also carries the optional rating.
The iPad read-only album detail renders that published track rating beside the track title; it remains display-only. Album ratings are likewise published and shown on iPad album rows/details.
**Backup and rollback decision (23 July 2026):** NAS-published snapshots are read-only iPad distribution/rollback artefacts, not direct backups of the live Mac master. Before tag write-back, implement explicit dated, checksummed master SQLite backups to the NAS and a verified restore workflow that retains the current master as a recovery copy. Create a backup before risky operations (especially tag write-back) and daily only after catalogue changes; retain 7 daily and 12 monthly master backups. Do not present snapshot import as normal master restoration.
The persistence layer creates a consistent standalone SQLite backup through SQLite's online-backup API and verifies its integrity while the live catalogue remains open. In Settings, **Back Up Master Database** stores a timestamped `.sqlite` file and SHA-256 `.manifest.json` under the selected snapshot/NAS destination's `MasterBackups` folder. Retention keeps the newest manifest-backed backup for each of the seven most recent days and twelve most recent months. A changed catalogue also creates at most one automatic backup on a day after a destination has been configured. **Restore Master Backup…** asks the user to select a backup manifest, verifies both checksum and SQLite integrity, checkpoints the live WAL, moves the current master into `~/Library/Application Support/MusicLibrary/Recovery`, then replaces and reopens it. A failed replacement attempts to restore the recovery copy. This remains the lightweight SQLite-only scheduled backup; **Complete Catalogue Archive** is the portable database-plus-managed-artwork workflow. Tag-write backups and source audio remain outside both formats.
**Snapshot publication decision (23 July 2026):** retain the current published snapshot plus three prior revisions (four revision payloads total), and automatically publish five seconds after the final catalogue change. Manual Publish Now remains immediate.
**External metadata decision (23 July 2026):** external metadata lookup is manually triggered only in version 1. Scanning/import never contacts a provider automatically, and every returned value remains a preview until the user explicitly accepts it into the catalogue.
The MusicBrainz adapter is available from each Import Inbox release proposal's **Search MusicBrainz…** button. It sends only the user-visible title and optional artist text after the user presses **Search MusicBrainz**, uses an identifiable User-Agent and a one-request-per-second request gate, and displays title/artist/date/country/catalogue-number/disc-count results in a preview sheet. It does not upload audio, alter catalogue data directly, or modify source files.
Selected MusicBrainz results are now persisted in schema 8 against their import proposal. **Use for Field Comparison** stores the chosen release; **Review MusicBrainz Fields…** provides independent title, artist, and disc-count toggles. Applying only updates the import proposal and appends `musicbrainz` provenance; catalogue records are still created only through the existing explicit approval and confirmation workflow. No source tag is changed.
The lookup provider keeps a session-only in-memory cache keyed by normalized title/artist, so repeating the same manual search reuses the prior response without another request. Temporary 429/5xx service responses and URL-loading failures retry at most twice with bounded delay; malformed/non-transient responses fail immediately. The cache does not persist search data across app relaunch, and no lookup occurs without an explicit Search action.
Schema 9 extends the selected external result and review sheet with country/region and catalogue number. Each is an independent toggle, and only accepted fields become part of the pending import proposal. When the existing approval/create action finally creates an album, it maps these accepted values into that album's country code and catalogue number; it still never edits source audio files.
**Artwork storage decision (23 July 2026, migration follow-through 10 August 2026):** new selected artwork is copied into managed catalogue storage, making it resilient to moved source folders and eligible for master backups and later iPad publication. Album Detail now offers an explicit **Make Portable** action for legacy path-only artwork outside managed storage. It verifies the source and copies before updating the existing artwork row; a failed database update removes only the newly copied managed file, while the original remains untouched. Managed artwork is shown as already portable, and missing legacy paths are reported without changing the row.
**Online lookup/privacy decision (23 July 2026):** textual metadata lookup runs only after an explicit user action. Scanning never contacts the internet automatically; source audio files are never uploaded by default. Any future acoustic fingerprint lookup is disabled by default and requires a clearly labelled user action plus approval before sending a derived fingerprint to a provider.
Playlists now have persistent rename and soft-delete operations, exposed from the playlist list's context menu. These operations increment the catalogue revision and are reflected in the next published snapshot.
Settings now also lists **Recently Deleted Playlists**. Restore returns the playlist and its existing ordered items, without touching tracks or media files.
An empty box set can also be moved to Recently Deleted and restored in Settings. The database refuses to delete a non-empty box set, so a visible album never loses its inherited physical placement; no media file is touched.
Playlist detail now supports moving an item earlier/later and removing it. The persistence layer renumbers its ordered items safely inside one transaction and increments the catalogue revision once per user action.
The Mac playlist detail has a Play action. It resolves saved items in playlist order and skips files that are currently unavailable; if none can be resolved it shows an error instead of replacing the current queue.
Possible duplicate assets are shown in Settings by shared verified content hash and path list. This is review-only: no duplicate is removed, moved, or relinked automatically.
Stored relink proposals are visible with before/after relative paths. The Mac requires an explicit confirmation before applying one, and also provides a discard action; both are database-only operations. Applying updates the stored path and revision; discarding leaves the asset and revision unchanged. Neither moves or renames media. A missing-file review may now create a proposal from a system-picked replacement file; it validates that the file is a readable regular audio/DSF file inside the asset's same registered available root. Automatic hash/signature discovery of candidates remains intentionally unimplemented, so no relink is proposed merely from a scan.
The macOS Import Inbox view was refactored into small row/summary helpers and now uses the current SwiftUI confirmation-dialog API. This prevents the compiler type-check failures previously seen when launching `swift run MusicLibraryMac`.
**Mac local/NAS library scope (29 July 2026):** `storage_root` schema version 15 adds a persistent `scope`: **This Mac only** or **NAS / iPad music**. Existing mounted `/Volumes/...` roots migrate to NAS / iPad music; other existing roots migrate to This Mac only, and the user can correct either classification in Settings. The Mac Albums toolbar has All Music, NAS / iPad Music, and This Mac Only filters. Albums with assets in both folders appear under both relevant filters. A published snapshot now selects only albums/assets from NAS / iPad roots; full Mac JSON/CSV exports remain intentionally complete. Settings exposes each folder's scope and an explicit **Rescan** action. The sidebar's former Import Inbox is now **Library Changes** and shows only the latest scan for each root rather than an unbounded duplicate path history; old batches remain in SQLite for traceability. `swift test` passed all 62 tests after this change.
**Safe rescan reconciliation (29 July 2026):** schema version 16 adds `root_scan_missing_asset`, a review-only association between a completed scan batch and assets whose root-relative paths were not found by that scan. `LibraryStore.startImportScan` creates this review only after a completed scan of an available root; unavailable/offline roots are never reconciled. Library Changes displays each candidate with its album, track, and root-relative path. **Mark Asset Missing** requires a destructive confirmation, changes only `digital_asset.availability` to `missing`, and clears that single review entry. It does not delete the track, album, catalogue history, or source file. The focused persistence test proves that an asset is retained until confirmation and remains retained afterward as a missing reference. `swift test` passes all 63 tests.
**Child-folder import (29 July 2026):** the Library Changes folder picker now includes **Scan Album Folder…**. The picked folder must be inside one registered available storage root; the store selects the deepest matching root and rejects unrelated folders. `ImportCandidatePayload.prefixed(relativeDirectory:)` turns scanner-relative paths back into registered-root-relative paths, preserving CUE timing/track fields. A child scan never performs missing-file reconciliation, because it deliberately sees only part of the root. Retrying a child batch uses its stored source folder rather than escalating to a full-root scan. `swift test` passes all 64 tests.
**Reviewed missing-reference cleanup (30 July 2026):** a missing-file review now has two deliberate catalogue-only outcomes. **Mark Catalogue Asset Missing** preserves the `digital_asset` record and marks its availability missing. **Remove Asset Reference** permanently deletes only the reviewed `digital_asset` row, after confirmation; SQLite cascades its temporary review row. It does not delete the track, album, contributor, playlist item, or source media file. The removal method requires a current completed-scan review row, so it cannot be called for arbitrary existing assets. The focused persistence test proves the asset reference disappears while its track remains. `swift test` passes all 65 tests.
**Manual replacement-file relink proposal (30 July 2026):** each current missing-file review now also provides **Choose Replacement File…**. The system picker returns a URL which `LibraryStore.proposeRelink` checks is a regular audio (or DSF) file beneath the same available bookmarked storage root. It derives the registered-root-relative path and stores an `asset_relink_proposal`; it never changes the live asset path, moves/renames/copies the selected media, or modifies tags. Settings remains the only place to explicitly apply or discard the proposal. The persistence layer now returns the existing proposal ID for an identical repeated proposal instead of returning a fabricated ID after SQLite's unique constraint ignored the duplicate. The existing relink test covers that deduplication; `swift test` passes all 65 tests.
**Rescan attention and relink verification (30 July 2026):** Library Changes now calculates **New audio files** by comparing each candidate's root-relative path with registered `digital_asset` paths under that same root; all scanned candidates remain behind an expandable diagnostic section. **Read Metadata for New Files** extracts and groups only those unregistered paths, preventing a routine full-root health rescan from creating repeat proposals for already-catalogued albums. Applying a relink proposal now reopens its registered root, verifies that its target is still a regular audio/DSF file, then applies the path and refreshes availability. A stale or non-audio target leaves the catalogue unchanged. The persistence test covers distinction of a known path from one new path; `swift test` passes all 66 tests.

**Scanning completion pass (30 July 2026):** `ImportScanner` now reports item-count, audio-count, and current-path progress during the recursive walk. The Mac holds this information only while a batch is actively scanning, then clears it after recording the terminal result, preventing stale progress from a finished/cancelled run. Library Changes distinguishes actual audio candidates from file-level failures, exposes every retained scan error, and gives each completed scan an explicit outcome: no supported audio, no catalogue changes, or the exact reviewed new/missing counts. This makes the intended workflow unambiguous: **Rescan** discovers paths and reconciliation only; **Read Metadata for New Files** is required only when the scan actually lists new, unregistered audio. The focused progress test increases the full suite to 67 tests.

**Library Changes refresh and proposal grouping correction (1 August 2026):** a retry now returns the newly created audit-batch ID, and the Mac selects that fresh batch immediately. Its detail view reloads whenever the batch status or recorded counts change, so the completed rescan result appears without manually selecting the same registered folder again. Metadata proposal identity now normalizes Unicode composition, collapses harmless whitespace, and ignores letter case for grouping only; the first source spelling is preserved for display and later review. If an otherwise matching album folder has a clear multi-track artist majority but exactly one track lacks `ALBUMARTIST` and has a divergent `ARTIST`, that one outlier joins the majority proposal; this covers a ripper writing a track/title-like value into `ARTIST` for one file. Same-titled albums in separate folders, and separate local/NAS registered roots, remain separate. No catalogue record, file path, or audio tag is changed by either correction. `swift test` passes all 72 tests.
**Mac lyrics editor layout (2 August 2026):** `LyricsEditor` no longer uses a `Form` for the editable lyrics content, avoiding the form label-column clipping seen in the modal. It now uses a scrollable `VStack`/`GroupBox` layout, a large bordered multiline `TextEditor` for manual plain/LRC text, bounded scrollable previews for saved lyrics, and a larger resizable sheet frame (minimum 760 × 700). Storage remains manual SQLite text with no provider/network or tag write-back behavior changed. `swift test` passes all 72 tests.
**Release proposal artwork layout (2 August 2026):** Mac Library Changes now loads each proposal's imported folder artwork from the existing proposal preview and presents it in a fixed left column. The middle column shows album title, artist, provenance, confidence/file summary, and creation status. The right column keeps Search MusicBrainz… plus the state-appropriate review, approve, dismiss, and create actions aligned at the trailing edge; proposed rows retain the expected Search, Approve, and Dismiss action set. This changes presentation only and does not alter proposal persistence or approval semantics. `swift test` and `swift build` pass all 72 tests.
**Explicit combined rescan and metadata action (2 August 2026):** Library Changes keeps the fast **Retry Scan** reconciliation action and the separate **Read Metadata for New Files** action, and now also offers **Rescan and Read Metadata for New Files**. The combined action starts a new audit batch, selects it immediately, waits for that batch to reach a completed state, and then invokes the existing new-file-only metadata pass exactly once. It never reads metadata during an ordinary rescan, never analyzes a failed/cancelled scan, and remains a no-op for a completed scan with no unregistered paths. This is intentionally explicit rather than changing the meaning of the existing Rescan button. `swift test` and `swift build` pass all 72 tests.
**Library management enhancements (3 August 2026):** Catalogue search now populates and uses the existing FTS5 index. It covers album/edition text, catalogue numbers and barcodes, aliases, track titles, contributor names, box-set titles, and direct/inherited location paths; writes rebuild it transactionally and retain the prior LIKE fallback. Physical locations now render as a hierarchy and support safe move/delete operations. Moves reject self/descendant cycles, while deletes explain and block remaining child, album, or box-set references. The location picker uses the full hierarchy path throughout the Mac editors. Added persistence coverage for safe moves and guarded deletion. `swift test` passes all 73 tests and `swift build` passes.
**Managed artwork migration (10 August 2026):** `ManagedArtworkStore.contains` now recognizes only paths inside the managed directory boundary, including symlink-resolved paths. `MusicDatabase.migrateAlbumArtwork` updates an existing album artwork row transactionally while preserving its identity and selected state. `LibraryStore.migrateArtworkToManagedStorage` verifies a legacy source, copies it into managed storage, updates the row only after the copy succeeds, removes the new copy on database failure, and never modifies/deletes the original. Album Detail exposes **Make Portable** only for path-only legacy artwork and labels migrated rows **Managed**. The focused persistence test covers path/source/selection preservation; `swift test` passes all 74 tests and `swift build` passes.
**Field-level catalogue activity history (11 August 2026):** `CatalogueActivity` now carries entity/field/old/new/source data while retaining the existing revision-marker shape. `MusicDatabase.incrementRevision(changes:)` writes marker and field rows atomically; album edits, track edits, and artwork add/migrate paths supply changed-field rows, while unrelated operations continue to write marker-only history. Activity timestamps are made strictly increasing per revision so rapid edits cannot be attributed to a later revision. Settings renders the previous and new values without changing the schema version or published snapshot contract. Focused persistence assertions cover album, track, and artwork diffs; `swift test` passes all 74 tests and the package build succeeds.
**Playlist and alias activity history (11 August 2026):** the same field-level audit stream now covers playlist creation/rename/soft-delete/restore/permanent removal, playlist-item add/remove/reorder, and album-alias add/remove. Each operation remains transactional and records only catalogue state; playlist ordering and recovery semantics are unchanged. Focused persistence assertions cover names, lifecycle status, membership/positions, and alias fields. The schema remains version 16 and the published snapshot contract is unchanged; `swift test` passes all 74 tests and the package build succeeds.
**Audit hardening — registered-root and CUE containment (12 August 2026):** `RegisteredPathSecurity` centralizes component-aware, symlink-resolved containment and safe root-relative path derivation. Import enumeration now rejects audio entries whose resolved target escapes a registered root; child-folder selection and replacement-file relink use the same boundary check instead of raw string prefixes. CUE `FILE` references reject absolute, parent-directory, and NUL-containing values before resolution, and an escaped reference is retained as a scan error rather than becoming a candidate. Regression coverage includes a parent-directory CUE escape and an audio symlink escape; the full Swift suite passes 76 tests. No media file, catalogue record, or user Application Support database was changed.
**Audit hardening — backup and snapshot safety (12 August 2026):** master-backup manifests now accept only canonical revisioned SQLite filenames and restore/retention resolve them through the registered-root boundary helper; traversal or non-canonical names are rejected before file access. Snapshot publishing refuses conflicting content for an existing revision, writes the new manifest through a temporary replacement, and preserves the prior manifest on replacement failure. The read-only client accepts only canonical `catalogue-<revision>.json` payload names, validates the remote checksum before cache mutation, and stages payload/manifest updates so the last verified pair remains usable if a later step fails. Regression coverage includes unsafe master names, conflicting revisions, unsafe snapshot names, and checksum fallback; the full Swift suite passes 79 tests. No media file, catalogue record, or user Application Support database was changed.

**Audit hardening — DSF/WAV container validation (12 August 2026):** `DSFMetadataReader` now uses checked arithmetic for format/data offsets, validates the `data` chunk identifier and declared payload against the actual file, rejects impossible sample/metadata offsets before reads, and bounds ID3 inspection to a valid trailing region. DSF duration calculation, PCM buffer sizing, output-byte accumulation, and generated WAV header fields now reject integer overflow or values outside the WAV format limits. Regression coverage includes overflowing format declarations, truncated/undersized data declarations, invalid metadata offsets, overflow-safe duration handling, and the existing DSF scan/playback fixtures; the focused Import Scanner suite passes 24 tests. No source audio or catalogue data was changed.

**Audit hardening — bulk playback repeated-work cleanup (12 August 2026):** `LibraryStore` now refreshes registered storage-root access once before resolving a disc, playlist, or explicit track-ID playback list, then resolves each `PlaybackAssetReference` against the already refreshed root state. A single-track lookup keeps the existing refresh and availability checks. Root access refresh now reloads the catalogue only when a root status/bookmark/path actually changed; unchanged playback requests no longer trigger a full `reload()` per track. The persistence suite passes 34 tests and the full Swift suite passes 80 tests. No playback ordering, availability, relink, or source-file semantics changed.

**Audit hardening — chunked background fingerprinting (12 August 2026):** explicit asset fingerprint verification now builds safe jobs from the current available registered roots, hashes source files in 1 MiB chunks on a utility detached task, and writes the same SHA-256/content-size signatures back only after hashing completes. It no longer loads an entire audio file into main-actor memory or blocks the Mac UI while hashing; security-scoped access is held for the registered root during each background job. A 2 MiB+ regression fixture verifies the digest, quick signature, and byte-for-byte source preservation; the full Swift suite passes 81 tests. No source audio or catalogue data is changed until the existing fingerprint database update step.
**Audit hardening — startup and scheduled-work reliability (12 August 2026):** `LibraryStore.start()` now uses a small retryable gate: concurrent initialization attempts are ignored, a successful initialization remains one-shot, and a failed initialization clears the gate so a later launch/retry can try again. Snapshot publication and master-backup file operations now run in utility detached tasks while database/status coordination remains on the main actor. Daily master-backup scheduling coalesces repeated reloads for the same revision, so a slow backup cannot create duplicate same-day archives. The focused import/snapshot suite passes 24 tests and the full Swift suite passes 82 tests. No source audio, catalogue data, or user Application Support database was changed by the test run.
**Audit hardening — bounded metadata and artwork requests (12 August 2026):** explicit MusicBrainz searches, release-detail requests, and cover-art downloads now use one shared 30-second `URLRequest` timeout. This keeps user-triggered lookups bounded when a NAS/VPN or external service is unavailable, while preserving the rule that no audio is uploaded and no catalogue/source file is changed by lookup or artwork download. A focused timeout regression and the full Swift suite pass 83 tests.
**Audit hardening — grouped Library Health root access (12 August 2026):** the available-asset health pass now groups candidates by registered storage-root ID, resolves each bookmark once, and holds that root's security-scoped access for the whole group. It still checks every stored relative path and writes the same availability result, but avoids reopening the same NAS/local root once per track. The full Swift suite passes 83 tests; no catalogue or source-file semantics changed.
**Audit hardening — fail-closed security-scoped operations (12 August 2026):** user-selected artwork, legacy artwork migration, snapshot publication, master-backup creation/restoration, and registered-folder bookmark creation now stop before filesystem or database work when macOS denies the security-scoped resource. Previously these paths could continue after a denied scope and report a later, less actionable filesystem error. The full Swift suite passes 83 tests; no catalogue, source audio, or backup data was changed by the test run.
**Audit exit preparation — generated-project synchronization (12 August 2026):** `xcodegen generate` restored the existing `CompanionPreferences.swift` source reference in `MusicLibraryPad.xcodeproj`, which had drifted from `project.yml`. `xcodebuild -project MusicLibraryPad.xcodeproj -list` now reports the expected `MusicLibraryPad`, `MusicLibraryPadShell`, and `MusicReadOnlyClient` targets and schemes. This is project bookkeeping only; no UI redesign or catalogue behavior changed.

**Audit exit verification (12 August 2026):** the complete debug and release Swift suites pass (83 tests in 8 suites), the release Swift package build passes, `xcodegen generate` is clean, `xcodebuild -project MusicLibraryPad.xcodeproj -list` reports the expected targets and schemes, a real Release iOS Simulator Xcode build succeeds, the Mac app packaging script succeeds, and `git diff --check` is clean. The final local error-path review found no new correctness issue: remaining best-effort `try?` uses are limited to cleanup, optional metadata/artwork fallbacks, or local UI-state persistence; the constant MusicBrainz URL construction does not depend on user input. The known AVFoundation `stringValue` deprecation is non-blocking and deferred as maintenance. No catalogue, source-media, or user Application Support data was changed, and no visual redesign work started.
**Import robustness correction (28 July 2026):** an approved release proposal could fail with SQLite `UNIQUE constraint failed: track.disc_id, track.number` when multiple audio files carried the same embedded track number (or number zero). The entire proposal was already transactional, so no partial catalogue album was committed; however, the raw error prevented the intended album from appearing. `MusicDatabase.confirmImportReleaseProposal` now preserves positive unique embedded positions and assigns the next free catalogue position for duplicate/invalid values. The focused persistence test imports duplicated `1` tags plus a `0` tag and verifies one album with tracks 1, 2, and 3. `swift test` passes (58 tests), and the rebuilt app was installed/relaunched from `/Applications/Music Library.app`. Source audio files and the Application Support catalogue database were not modified by the update.

### Goal

Automatic publication is already observable and bounded; do not regress it while working on the next capability.

### 12 August 2026 visual review checkpoint

The user requested an internet-informed UI review before more feature work. The review compared the current Mac surfaces with Apple macOS HIG patterns, Apple Music's MiniPlayer, Roon album/queue/identification flows, and MusicBrainz Picard's candidate and metadata comparison layout. The product direction is now fixed in `BUILD_PLAN.md`: artwork-first library browsing, compact source/edition/health badges, progressive disclosure for raw metadata, a resizable MusicBrainz comparison workspace, and an artwork-led persistent player. No source code, schema, catalogue data, or application-support database was changed in this documentation checkpoint.

### 12 August 2026 audit and hardening gate

Before starting the visual implementation workstream, the existing Mac catalogue/player was audited for correctness, performance, resilience, and security. The baseline is healthy (`swift test` 74 tests, debug/release package builds, `xcodebuild -project MusicLibraryPad.xcodeproj -list`, `git diff --check`), and no source audio or user catalogue data was changed by the audit. The review nevertheless identified hardening work that must precede UI redesign:

- Registered-root, child-folder, relink, and CUE paths need component-aware containment after symlink resolution; simple string-prefix checks and arbitrary CUE `FILE` values are not sufficient.
- Master-backup restore must reject manifest path traversal. Snapshot publication/cache replacement must not remove the last good manifest before a replacement is verified.
- DSF/WAV header arithmetic and allocation sizes need overflow/truncation checks before playback or catalogue inspection.
- Full-file fingerprinting, asset verification, and other avoidable I/O currently run on the Mac main actor; startup retry, scheduled backup duplication, URL/database waits, and swallowed errors also need reliability cleanup.

The execution order is now one tested slice at a time: (1) path/CUE containment, (2) backup/snapshot validation and atomicity, (3) DSF/WAV validation, (4) main-actor/performance and reliability cleanup, then (5) full validation, documentation, commit, and push. The visual foundation, Albums source filter, grid/list presentation, and other artwork-first UI work must not begin until the hardening exit criteria are met. No duplicate handoff file is to be created; this file remains the canonical continuation document.

### Audit hardening exit (12 August 2026)

All implementation slices and release/exit verification in the pre-UI audit are complete: path/CUE containment, backup and snapshot safety, DSF/WAV validation, playback/fingerprint/startup reliability, bounded network requests, grouped Library Health access, fail-closed security-scoped operations, generated-project synchronization, full Swift debug/release validation, Mac packaging, and a real Release iOS Simulator build. The visual redesign has not started, and no catalogue or source-media data was changed by this audit.

### Existing-edition import attachment (23 August 2026)

The first post-audit workflow gap is implemented across `MusicDomain`, `MusicPersistence`, `MusicApplication`, and the Mac app. A proposed Library Changes release now has direct **Create New Edition**, **Attach to Existing Edition**, and **Dismiss** actions; there is no redundant **Approve for Later** step. Legacy approved rows remain accepted. The creation or attachment transaction records approval and the selected catalogue result together. The attachment sheet searches active catalogue editions and displays an explicit imported-file-to-catalogue-track preview. Populated targets require an exact disc set and per-disc track count; empty targets can receive the imported structure. Catalogue titles, credits, artwork, and edition metadata are never overwritten. Root-relative asset paths are checked for reuse and every condition is revalidated inside the attachment transaction. Repeating the same attachment is idempotent; mismatch tests verify atomic rollback and no revision. `swift test` passes 87 tests in 8 suites. No user Application Support catalogue or source media was touched by development validation.

### 23 August 2026 icon and responsive playback checkpoint

The Mac release is now bundle version 0.2 (build 2) and uses the repository-owned `Packaging/AppIcon-1024.png` source plus `Packaging/AppIcon.icns`. `Scripts/package-mac-app.sh` copies the icon into `Contents/Resources`; the resulting `build/Music Library.app` passes plist, icon-dimension, and code-signature verification. The icon intentionally combines a vinyl record, compact disc, archive card, and waveform to represent a catalogue and player without imitating another product's mark.

`PlaybackController` no longer performs slow network opens, DSF-to-PCM conversion, `AVAudioPlayer` construction, or `prepareToPlay()` on the main actor. A serial user-initiated loader performs that work, publishes `isLoading` and `loadingTitle`, and uses a monotonically increasing generation so a superseded NAS request cannot take control later. Selecting a new track stops the old player promptly; the MiniPlayer displays a spinner and `Now Loading “title”…` until preparation succeeds or fails. This improves responsiveness and acknowledgement, not NAS bandwidth or DSF conversion speed. The final release package and full 87-test suite pass.

### 23 August 2026 packaged icon and DSF progress checkpoint

Bundle version 0.3 (build 4) replaces the earlier preview-derived icon with a repository-owned transparent 1024-pixel source and a system-decodable multi-resolution ICNS. `Scripts/prepare-app-icon.swift`, `Scripts/build-app-icon.sh`, and `Scripts/build-icns.swift` make the transformation reproducible without relying on the current macOS `iconutil` encoder, which rejected otherwise valid iconsets. The plist names `AppIcon.icns` explicitly. The packaging script reads the plist version and writes `build/Music Library 0.3.app`; the exact icon is copied into the bundle, the bundle is ad-hoc signed, and the stable installed copy at `/Applications/Music Library.app` was refreshed with Launch Services. Plist linting, embedded-icon checksum comparison, direct AppKit rendering, system ICNS decoding, and strict code-signature verification pass.

First-play DSF conversion now publishes actual input-byte completion from `DSFPCMTranscoder`. The MiniPlayer shows a determinate progress bar, integer percentage, and a smoothed approximate remaining time once enough progress has been observed. At 100% it changes to **DSF conversion complete — preparing playback** while `AVAudioPlayer` opens the derived PCM file. A cached DSF reports completion immediately. Ordinary audio/NAS opening remains indeterminate because `AVAudioPlayer(contentsOf:)` exposes no byte-level load callback. Progress updates are generation-guarded, so a superseded slow request cannot update the newest selection. The monotonic progress regression test is included in the full 87-test suite; the Release package, installed bundle, plist, icon, and signature all pass validation.

### 23 August 2026 DSF playback-cache management checkpoint

`DSFPlaybackCache` owns only replaceable `.wav` conversions inside `~/Library/Caches/MusicLibrary/DSFPlayback`; it neither considers nor removes files outside that directory, symbolic links, hidden/partial conversion files, or any source DSF. `DSFPlaybackCachePreferences` persists a 10 GiB default with a clamped 2–100 GiB range. Cache hits update modification time, which is the LRU signal. A completed DSF conversion trims oldest entries when over budget, opening Settings also reconciles an old oversized cache, and lowering the limit trims immediately. The current playing conversion is excluded from cleanup, and `PlaybackController` prevents new playback from starting during the brief mutating cache operation.

Settings > DSF Playback Cache shows binary-formatted usage, the number of cached conversions, the maximum-size stepper, and a confirmed **Clear DSF Cache** action. Clear removes only unprotected derived conversions; the originals remain untouched and replay regenerates them. The implementation is in `Sources/MusicApplication/DSFPlaybackCache.swift`, `DSFSupport.swift`, `PlaybackController.swift`, and `Sources/MusicLibraryMac/MusicLibraryMacApp.swift`, with isolated-cache LRU, clear/protection, conversion, and preference-range tests in `ImportScannerTests.swift`. Bundle version 0.4 (build 5) is the sequential Mac delivery for this slice.

The rebuilt full Swift baseline passes 90 tests in 8 suites. `Scripts/package-mac-app.sh` produced the signed versioned delivery at `build/Music Library 0.4.app`; its Info.plist reports version 0.4 (build 5), `plutil -lint` passes, and `codesign --verify --deep --strict` succeeds. The same bundle was installed at `/Applications/Music Library.app`; the installed executable and packaged executable have matching SHA-256 digests, the installed artwork digest matches the repository application icon, and the verified installed executable was launched successfully from `/Applications` (PID 71092 during the delivery smoke check).

### 24 August 2026 Mac validation-release checkpoint

The complete debug and release Swift suites were rebuilt on 24 August 2026 and both passed **90 tests in 8 suites**. Release compilation included the Mac, iPad shell, shared UI, persistence, application, and test products; the only compiler diagnostic remains the known non-blocking AVFoundation `AVMetadataItem.stringValue` deprecation in `EmbeddedMetadataExtractor.swift`.

`Packaging/MusicLibraryMac-Info.plist` now advances the user-facing Mac bundle to version **0.5 (build 6)**. The next package is `build/Music Library 0.5.app`; the packaging script must continue to copy `AppIcon.icns`, ad-hoc sign the bundle, and pass plist/signature checks. The stable installed path remains `/Applications/Music Library.app`. This checkpoint changes no catalogue, source audio, snapshot, or user Application Support data.

This is the implementation-to-real-library validation boundary. The next user-run checks are in `MAC_AND_NAS_TESTING.md`: one-click create/attach and duplicate avoidance, local playback and playlist behavior, NAS/DSF loading acknowledgement and latest-selection behavior, offline/reconnect recovery, long-session playback, large-library scroll/search, and VoiceOver/contrast inspection. Report those results before opening another Mac feature slice. Automatic hash-based relinking, snapshot-to-master reconstruction, WAV/DSF/other non-FLAC tag write-back, internet lyrics providers, AI modules, live NAS endurance, and iPad device validation remain explicitly deferred.

### 25 August 2026 physical-only album-entry checkpoint

The Mac Albums toolbar now has a dedicated **Add Physical-only Album** workflow for CDs that are not represented by digital files. The form preselects CD availability, accepts the same edition metadata as a normal album, allows a structured physical location or an explicit **Location unknown for now** state, and stores an optional physical note (for example, shelf or box text). Saving creates one catalogue album with no discs, tracks, or digital-asset rows; its derived digital availability is `none`, so no player controls are shown. The album can be edited later and digital audio can be attached through the existing import flow without changing the physical identity.

The slice adds domain and persistence coverage for known and unknown physical locations. The complete debug and release suites both pass **93 tests in 8 suites**. The known non-blocking compiler diagnostic remains the AVFoundation `AVMetadataItem.stringValue` deprecation in `EmbeddedMetadataExtractor.swift`.

`Packaging/MusicLibraryMac-Info.plist` now reports version **0.6 (build 7)**. `Scripts/package-mac-app.sh` produced and ad-hoc-signed `build/Music Library 0.6.app`; plist linting, embedded icon presence, and strict code-signature verification pass. The package is ready for the user test in `MAC_AND_NAS_TESTING.md` section **A0. Manual physical-only album**. This validation changed no source audio, catalogue database, snapshots, or user Application Support data.

### 29 August 2026 complete manual physical-album checkpoint

The prior split between generic **Add Album** and **Add Physical-only Album** was too easy to misunderstand: the generic form hid location until its CD toggle was enabled and could not link contributors. The Albums toolbar now opens one complete **Add Physical Album** form. It requires a title, at least one named contributor, and an explicit placement choice. Placement can be a direct hierarchical location, an existing box set, or **Unknown**; a new location and parent can be created and selected inline. The form also captures edition label, release/country, label, catalogue number, barcode, remaster year, media format, disc count, physical note, general note, rating, and favourite state. Album editing now preserves correction access to those structured fields and notes.

`NewAlbumContributorCredit` validates manual role links. `MusicDatabase.createAlbum` accepts contributor drafts and writes the album, optional box membership, reused-or-new contributor identities, and ordered role joins in one transaction with one revision. Exact contributor names are reused case-insensitively; invalid contributor or placement data leaves no partial record. `LibraryStore` exposes this atomic workflow and returns newly created physical locations so the editor can select them immediately. Focused tests cover trimming/validation, multi-role linking and reuse, and rollback. Debug and release suites both pass **96 tests in 8 suites**. The known non-blocking AVFoundation `AVMetadataItem.stringValue` deprecation remains unchanged.

`Packaging/MusicLibraryMac-Info.plist` advances to version **0.7 (build 8)** and `MAC_AND_NAS_TESTING.md` A0 now covers contributors, direct/box/unknown placement, inline location creation, search, editability, and the absence of digital playback. The sequential package is `build/Music Library 0.7.app`. This development validation does not open or modify the user's live Application Support catalogue or any source media.

### 30 August 2026 catalogue maintenance and complete-archive checkpoint

Settings now has a distinct **Catalogue Maintenance** section. **Review Safe Cleanup…** previews three narrow categories and lets the user opt each category in or out: superseded terminal import batches (keeping the newest per registered root/source), contributors that have no album or track credit, and physical-location nodes that are not an album/box location or an ancestor of one. Cleanup creates a complete local recovery archive before its single transaction and increments catalogue revision once only when rows are actually removed. It does not remove albums, tracks, playlists, linked people/locations, registered roots, source audio, or artwork in use.

**Export Complete Catalogue Archive…** creates a normal `.musiclibraryarchive` folder containing a consistent SQLite online backup, every file in app-managed Artwork, and a manifest with sizes, SHA-256 checksums, original recorded artwork paths, revision, and date. Verification rejects unsafe names, missing/unexpected files, symlinks, checksum differences, unsupported schema, and failed SQLite integrity. **Restore Complete Catalogue Archive…** stages and verifies before closing the live database, creates a complete pre-restore local archive, keeps a physical rollback database/artwork directory until reopen succeeds, remaps exact historical managed-artwork paths, and restores the rollback on installation failure. Source audio and FLAC tag-write backups are deliberately excluded.

**Reset Catalogue…** is separate from cleanup and requires the exact text `RESET`. It creates a complete local recovery archive first, clears catalogue/import rows and managed artwork, but preserves registered storage roots so local/NAS folders can be rescanned. The operation never deletes or modifies source media. The persistence and archive regression tests cover cleanup boundaries, typed reset/root preservation, complete archive creation/staging, recorded artwork-path mapping, missing managed-artwork refusal, and tamper rejection. The full debug and release baselines pass **101 tests in 9 suites**, and the production build succeeds with only the pre-existing non-blocking `AVMetadataItem.stringValue` deprecation warning. Bundle metadata advances to **0.8 (build 9)**.

`Scripts/package-mac-app.sh` produced and ad-hoc-signed `build/Music Library 0.8.app`. Plist linting, embedded `AppIcon.icns`, and strict deep signature verification pass. The same bundle is installed at `/Applications/Music Library.app`; its Info.plist reports version 0.8 (build 9), and the installed and packaged executables have the same SHA-256 digest. Packaging and validation did not launch the app, open the live catalogue, or modify source audio.

### 22 September 2026 MusicBrainz physical-album prefill and cover checkpoint

The **Add Physical Album** form now has an explicit **Find on MusicBrainz…** action. The lookup sends only the user-entered title and optional artist after the user presses **Search MusicBrainz**. It lists release candidates, loads the selected release details, and shows cover artwork plus the track listing for review. **Use Selected Release** fills the returned title, release year, country/region, record label, catalogue number, barcode, media format, disc count, and primary artist contributor. The form then previews the selected cover and lets the user explicitly save it into managed artwork storage when the album is submitted; the album and cover row are created atomically. Existing placement, notes, and additional contributor rows remain under the user's control; the catalogue record is still created only when the user submits the physical-album form. No audio file or source tag is touched. Empty contributor rows now show an inline explanation because they keep the submit button disabled.

`ExternalReleasePreview` now decodes the physical-edition fields returned by MusicBrainz. The Mac application downloads the selected Cover Art Archive front image only when the user leaves **Save cover with album** enabled and submits the form, copies it into managed artwork storage, and cleans it up if the atomic catalogue write fails. The focused provider and persistence regressions cover label, barcode, format, release year, track-list decoding, and atomic front-artwork attachment. The rebuilt debug and release suites pass **102 tests in 9 suites**. `Scripts/package-mac-app.sh` produced and ad-hoc-signed `build/Music Library 0.10.app` (build 11); its plist and strict signature checks pass, and the same executable is installed at `/Applications/Music Library.app`. Packaging did not launch the app, open the live catalogue, or modify source media.

### 26 September 2026 Album detail information hierarchy checkpoint

Album Detail in `Sources/MusicLibraryMac/MusicLibraryMacApp.swift` now uses the open hero area below the title for the catalogue summary: country, catalogue number, barcode, format, remaster year, rating, and physical location. Contributor credits and their edit/credited-name/remove actions are also presented there, with an inline add action; the former full-width Contributors section is no longer repeated below the tracks. The selected cover has a visible **Change Cover…** action beside it, using the existing explicit image importer and managed-artwork workflow.

The former standalone **Source file tag write-back** section is removed from the album page. Its explicit **Preview FLAC Tag Changes…** action remains in the **Album Actions** menu for albums with catalogue discs, and the existing preview, backup, verification, and journal safeguards are unchanged. Artwork provenance and **Make Portable** remain available under a collapsed **Artwork management** disclosure so the cover is not duplicated at the bottom by default. This is a presentation-only Mac change: it does not alter catalogue schema, source audio, artwork safety, or write-back authorization semantics.

`swift build`, `swift test`, and `swift test -c release` pass with 102 tests in 9 suites. `Scripts/package-mac-app.sh` produced `build/Music Library 0.11.app` (build 12); its plist lint and strict deep code-signature verification pass. The known non-blocking `AVMetadataItem.stringValue` deprecation remains. Packaging and validation did not launch the app, open the live catalogue, or modify source audio.

### 27 September 2026 R0 visual foundation and Album Detail checkpoint

The first whole-app redesign slice is implemented. `Sources/MusicLibraryMac/LibraryDesignSystem.swift` adds reusable native Mac panels, section headers, metadata grids, status pills, and the connected `AlbumIdentityHeader`. `LibraryDesignPreviews.swift` contains isolated populated and sparse physical-only fixtures; the previews do not start `LibraryStore`, open Application Support, or read personal media. `AlbumDetail` now uses a reading-oriented `ScrollView`: album title, primary artist, the complete Other titles list and its add/remove actions, catalogue metadata, credits, availability, and one cover-change action are together at the top; the duplicate Other titles panel below Tracks has been removed; tracks are grouped by disc; infrequent edit/remove/metadata controls are in contextual menus; collection notes have their own compact panel; artwork provenance and portability are in a separate Artwork workspace rather than a repeated bottom section. The sidebar labels now use Browse, Collection, and Imports.

This slice changes presentation only. It does not change the schema, catalogue writer boundary, MusicBrainz request policy, artwork-copy safeguards, source-audio behavior, playback services, or tag-write authorization. `swift build`, `swift test`, and `swift test -c release` pass with 102 tests in 9 suites. `Scripts/package-mac-app.sh` produced `build/Music Library 0.13.app` (build 14); plist lint and strict deep code-signature verification pass. The Mac was locked during delivery, so the final interactive screenshot walkthrough remains pending and is not claimed as complete. The known non-blocking `AVMetadataItem.stringValue` deprecation remains.

### 27 September 2026 alternative-title empty-state correction

When an album has no alternative titles, Album Detail now omits the entire **Other titles** section rather than rendering an empty placeholder. The add action remains available from the **Album Actions** menu, while albums that already have variants keep the inline **Add title** action beside the identity information. This keeps the identity area quiet without making the workflow unavailable. The correction remains presentation-only and preserves the `album_alias` model and search behavior.

`swift build`, `swift test`, and `swift test -c release` pass with 102 tests in 9 suites. `Scripts/package-mac-app.sh` produced `build/Music Library 0.14.app` (build 15); plist lint and strict deep code-signature verification pass. The Mac was locked during delivery, so the final interactive screenshot walkthrough remains pending and is not claimed as complete. The known non-blocking `AVMetadataItem.stringValue` deprecation remains.

### 27 September 2026 R0/R1 shell, Settings, and fixture checkpoint

The Mac shell now uses one sidebar and one main workspace. Albums, contributors, box sets, imports, and playlists open their selected object in the workspace with a labelled Back action; changing destinations clears stale selections while preserving the selected destination's browsing context. Settings now routes through functional General, Playback, Music Folders, iPad Sharing, Backup & Restore, and Advanced categories. Existing service actions remain in their appropriate category and keep the same safety guards.

`LibraryDesignPreviews.swift` now contains isolated browse and physical-entry fixtures at regular and compact widths, including sparse physical-only data, long titles, multi-disc metadata, MusicBrainz review, artwork choice, and placement. These previews use synthetic domain values only; they do not start `LibraryStore`, open Application Support, contact MusicBrainz, or read personal media. This slice does not change the catalogue schema or write boundary.

`swift build`, `swift test`, and `swift test -c release` pass with 102 tests in 9 suites. `Scripts/package-mac-app.sh` produced `build/Music Library 0.15.app` (build 16); plist lint and strict deep code-signature verification pass. The Mac was locked during delivery, so the final interactive screenshot walkthrough remains pending and is not claimed as complete. The known non-blocking `AVMetadataItem.stringValue` deprecation remains.

### 27 September 2026 R2 Album Detail and import-card refinement checkpoint

Release-proposal cards now place the status pill inside the trailing action stack above **Search MusicBrainz…**. The previous top-right overlay was removed, so the status cannot collide with the lookup control at narrow or wide card sizes. The status remains textual and icon-led, with created, dismissed, and pending states distinguishable without relying on colour alone.

Album Detail now opens in a reading-oriented state. The toolbar's **Organize** action enters an explicit edit boundary; only there are album editing, cover selection/management, Other title add/remove, contributor edit/remove, disc reorder/remove, track edit/add/remove, credit changes, and FLAC tag-preview controls available. Read mode keeps playback and non-mutating track inspection actions available. The Artwork menu can open the selected cover in a focused viewer, while artwork management stays in Organize. This is a presentation and workflow change only: the Mac remains the sole catalogue writer, edits remain catalogue-only, managed artwork copy safeguards are unchanged, and source audio is never changed by these controls.

`MusicLibraryMacApp.swift`, `LibraryDesignSystem.swift`, and the isolated identity previews implement this slice. `swift test`, `swift test -c release`, `swift build`, and `git diff --check` pass; both test configurations pass 102 tests in 9 suites. The user-facing bundle is advanced to `build/Music Library 0.16.app` (build 17); final plist/signature checks are performed after packaging. The known non-blocking `AVMetadataItem.stringValue` deprecation remains, and interactive visual verification is still pending until the Mac is unlocked.

### Next safe slice

**BUILD_PLAN.md section 12 remains the controlling redesign specification.** R2 is complete: Album Detail has an explicit reading/Organize boundary, a focused artwork viewer, and reduced track/credit editing clutter while preserving the new workspace/back behavior. The next implementation slice is R3's batched artist and availability summaries.

The plan explicitly supersedes the old permanent three-column presentation and “UI implementation complete” gate. Do not restart Phase 0 or rebuild the existing persistence/player services. Barcode/release-URL lookup and optional MusicBrainz track creation are planned functional work, not existing capabilities. R10/iPad and deferred providers remain a separate boundary. No chat was created or messaged as part of preparing this plan.

The preceding implementation was validated with 102 tests in debug and release. For the next slice, begin R3's batched artist and availability summaries, then perform the pending interactive visual walkthrough on an unlocked Mac. Do not expand into barcode/release-URL lookup or iPad work in this slice.

### Existing real-library acceptance boundary

The local/NAS folder workflow, safe scanning/reconciliation workflow, one-step new-versus-existing-edition import decision, MusicBrainz-assisted and manual physical-album entry, safe catalogue cleanup/reset, portable complete archive/restore, legacy-artwork migration, field-level catalogue activity history, audit hardening, branded Mac packaging, responsive slow-file loading, configurable DSF PCM caching, and the artwork-first Mac presentation workstream are implemented. The next safe boundary is user acceptance of the Album Detail hierarchy/artwork actions plus `MAC_AND_NAS_TESTING.md` sections **A0. Manual physical album** and **3.0 Catalogue cleanup and complete archive**, especially MusicBrainz field prefill, export, restore with covers, tamper refusal, and optional reset/root preservation. Do not perform those destructive live-catalogue checks automatically. Automatic hash-based relinking, snapshot-to-master reconstruction, WAV/DSF/other non-FLAC tag write-back, internet lyrics providers, AI modules, live NAS endurance, and iPad device validation remain deferred; the provider/format choices in the Open Decisions section still require the user.

## 13. Planned implementation order after the next slice

Do not implement all of this at once. Complete and test one vertical slice per commit group.

1. Duplicate detection and safe relocation proposals.
5. Digital assets, availability health, duplicate detection, and relocation.
6. Lossless playback engine, queue, and playlists.
7. Library Health, soft delete/recovery, edit history, JSON/CSV export.
8. Phase 4 Mac-first tag write-back and manual lyrics are implemented. FLAC Vorbis comments are the only supported source-file write format: preview, full original backup, temporary replacement, re-read verification, retained JSON journal, and journal-based undo. WAV+CUE, DSF, and all other formats remain catalogue-only. Manual plain/LRC lyrics are stored in SQLite with language, source, and user-edited status; no network lyrics provider is active.
9. Mac snapshot publisher and validation harness.
10. Read-only iPad client, manifest check, snapshot replacement, and SMB root mapping.
11. AI/OCR/music generation last and behind provider protocols.

The detailed acceptance criteria and algorithms for later phases are in `IMPLEMENTATION_SPEC.md`.

## 14. Documentation maintenance policy

After every completed slice, update all applicable documents in the same commit:

- `HANDOFF.md`: current status, tests, limitations, precise next slice, known issues, and any changed command/environment fact.
- `IMPLEMENTATION_SPEC.md`: implementation status and any architectural/schema/invariant change.
- `BUILD_PLAN.md`: roadmap or user-facing scope changes only.

Do not merely write “implemented X.” State the files/modules affected, tests run, what still does not work, and the next safe starting point. This is what makes a context-recovery handoff useful.

## 15. Session-resume prompt

Use this prompt for a new coding agent:

```text
Resume the Music Library project in /Users/patrickshi/Documents/Codex/Music Library.

Read HANDOFF.md first, then IMPLEMENTATION_SPEC.md and BUILD_PLAN.md. Treat their fixed
decisions and invariants as requirements. Inspect git status and the latest commits before
editing. Run swift test to establish the actual baseline.

Continue only the exact next slice stated in HANDOFF.md. Keep all SQLite operations inside
MusicDatabase, preserve Mac-only catalogue writes, add focused tests, run swift test and Git
whitespace checks, update all handoff/status documentation, commit, and push with normal Git
HTTPS. Do not use gh, destructive Git commands, or modify the user's Application Support
database without explicit permission.
```

## 16. Open decisions requiring the user

Do not silently choose these when their implementation becomes necessary:

- Future source-file write support beyond the Phase 4 FLAC/Vorbis matrix: WAV+CUE, DSF, AIFF, ALAC, MP3, and other containers each need a separately reviewed implementation.
- Exact lyrics and AI provider selections remain deferred. The lyrics UI intentionally has no internet provider enabled and supports manual import/edit only until the user selects a service and accepts its terms.

The user has already decided: iPad first; SMB for companion audio access; no CD ripping; manual and automatic Mac snapshot publishing; current plus three prior published snapshots with a five-second automatic-publish delay; explicit NAS master backups; manual preview-only metadata lookup; managed artwork storage; device-local companion listening preferences; explicit unknown CD locations; and shared 1–5 catalogue ratings.
