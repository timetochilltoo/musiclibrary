# Music Library — Product and Build Plan

Original plan date: 22 July 2026

Last roadmap review: 1 October 2026

Current delivery (1 October 2026): R3's browsing foundation adds batched recorded-artist and asset/root availability summaries, artist sorting, independent ownership/availability/source filters, locally retained browse preferences, debounced guarded search, and actionable empty states. Cards and list rows show artist, edition/year, physical format, digital state, and named sources. This Mac now uses measured local-volume information from authorized registered folders, including locally attached drives; unknown/offline folders remain available by name. Publication scope is not evidence of physical storage location. Remaining R3 acceptance covers compact/wide and large-library visual/performance checks, filter/search/back restoration, and real mounted-volume interaction. HANDOFF.md's current resume records the current artifact and exact validation status.

Detailed coding handoff: [IMPLEMENTATION_SPEC.md](IMPLEMENTATION_SPEC.md)

Operational continuation guide: [HANDOFF.md](HANDOFF.md)

Implementation baseline (22 September 2026): the Mac catalogue, retained local/NAS authorization, safe scanner and review queue, explicit metadata comparison, digital assets, local playback and playlists, FLAC tag-write safety, manual lyrics, recovery/backup/export, snapshot publication, and the read-only companion foundation are implemented. The artwork-first Mac redesign is complete across Albums, the persistent player, Library Changes, playlists, and Settings. The current package is version 0.10 (build 11) and the rebuilt suite passes 102 automated tests in 9 suites. It includes a branded Dock icon, creates or attaches a reviewed release in one atomic action, keeps the UI responsive with a visible loading state while preparing slow NAS/DSF playback, provides a bounded user-configurable DSF PCM cache, one complete manual physical-album form with explicit MusicBrainz release prefill and optional managed cover import, preview-first catalogue cleanup, typed-confirm reset, and a checksummed complete catalogue archive containing SQLite plus managed artwork. Live NAS endurance and iPad device validation remain deliberately deferred. See [HANDOFF.md](HANDOFF.md) for the current Git baseline and next validation boundary.

Current baseline (27 September 2026): version 0.16 (build 17), with R0/R1 and the R2 Album Detail refinement implemented on top of the existing catalogue services. R2 moves release-proposal status into the action column so it cannot overlap Search MusicBrainz, makes Album Detail read-only by default with an explicit Organize mode for album/track/disc/credit/cover edits, and adds a focused cover-art viewer while keeping artwork management behind Organize. Read-only track rows retain playback, metadata, lyrics, and playlist actions; edit and destructive actions are only exposed in Organize. The earlier R0/R1 foundation remains: shared native Mac visual primitives, isolated SwiftUI fixture previews, identity-area Other titles, no empty alternative-title section, a sidebar plus one main workspace with explicit Back actions, and functional Settings category routing. Debug/release tests both pass 102 tests in 9 suites; the 0.16 packaged bundle must pass plist and strict signature checks. Interactive visual verification is still pending because the development Mac was locked during delivery. The earlier visual workstream remains superseded by **section 12: Whole-app experience redesign**, which continues to control the remaining work. The existing architecture and data-safety invariants remain authoritative.

Real-library acceptance remains necessary for local/NAS playback endurance, slow DSF loading, offline/reconnect handling, and physical iPad behavior. Those checks cannot be proven by repository tests alone. They do not prevent isolated design and implementation work on section 12.

## Historical execution gate — audit hardening before visual redesign (12 August 2026)

The existing Mac catalogue and player received a release-oriented audit before the artwork-first UI pass. The audit found no evidence of a data breach or catalogue corruption, and its defensive and reliability actions are complete. The gate is closed and the visual implementation workstream is active.

The hardening workstream is executed as small, independently tested slices:

1. **Path and CUE safety:** enforce component-aware, symlink-resolved containment for registered roots, child-folder imports, replacement/relink paths, and CUE `FILE` references. Reject absolute/parent escapes and add traversal/symlink regression tests.
2. **Backup and snapshot safety:** validate manifest filenames and archive paths, preserve the last known-good manifest until the replacement is verified, and make local/NAS cache replacement pair-consistent and bounded.
3. **Audio-container validation:** make DSF/WAV arithmetic overflow-safe, reject malformed/truncated headers before allocation or playback, and add malformed-file tests for the supported catalogue/playback paths.
4. **Reliability and performance:** move full-file fingerprinting and other avoidable blocking work off the main actor, add bounded network/database waits, prevent startup failure from permanently disabling retry, and remove duplicate scheduled backup work.
5. **Exit verification:** run focused tests after each slice, then the complete debug/release Swift test and build checks, update `HANDOFF.md`, commit, and push. Only after this exit review may the visual foundation begin.

These changes preserve the fixed product invariants: the Mac remains the only catalogue writer, scans and lookups remain explicit and non-mutating, source audio is never rewritten by review actions, NAS publication remains snapshot-based, and the later UI redesign must not alter persistence semantics.

**Hardening progress (12 August 2026):** the registered-root/CUE containment, backup/snapshot safety, DSF/WAV validation, playback repeated-work cleanup, chunked background fingerprinting, startup retry, scheduled publication/backup isolation, bounded network request, grouped Library Health, and fail-closed security-scope slices are complete and independently tested. Final release/exit verification is complete, and the user has explicitly started the visual redesign workstream.

**Import-to-existing-edition workflow (23 August 2026):** a proposed release now offers two explicit outcomes without a preliminary approval step: create a new edition, or attach its digital files to a selected existing edition. Either successful choice records approval and the catalogue result atomically. Before attachment, the Mac shows every imported-file-to-catalogue-track pairing. A populated edition must have an exact disc set and per-disc track count; an empty edition may receive the imported disc/track structure. Catalogue album/track titles, credits, artwork, and edition metadata are preserved, reused root-relative paths are rejected, and compatibility is revalidated inside the same transaction. This closes the duplicate-album workflow gap without guessing identity or changing source files.

**Audit hardening — bounded metadata and artwork requests (12 August 2026):** explicit MusicBrainz searches, release-detail requests, and cover-art downloads now share a 30-second `URLRequest` timeout. The request policy is applied both in the metadata provider and in Mac artwork actions, so a disconnected NAS/VPN or captive network cannot leave a user-triggered lookup waiting indefinitely. Audio files are still never uploaded by these actions, and no catalogue or source-file semantics changed. Regression coverage verifies the shared timeout policy; the full Swift suite passes 83 tests.
**Audit hardening — grouped Library Health root access (12 August 2026):** the available-asset health pass now groups candidates by registered storage-root ID, resolves each bookmark once, and holds that root's security-scoped access for the whole group. It still checks every stored relative path and writes the same availability result, but avoids reopening the same NAS/local root once per track. The full Swift suite passes 83 tests; no catalogue or source-file semantics changed.
**Audit hardening — fail-closed security-scoped operations (12 August 2026):** user-selected artwork, legacy artwork migration, snapshot publication, master-backup creation/restoration, and registered-folder bookmark creation now stop before filesystem or database work when macOS denies the security-scoped resource. Previously these paths could continue after a denied scope and report a later, less actionable filesystem error. The full Swift suite passes 83 tests; no catalogue, source audio, or backup data was changed by the test run.

**Audit exit preparation — generated-project synchronization (12 August 2026):** regenerating with the repository's `project.yml` restored the existing `CompanionPreferences.swift` source reference in `MusicLibraryPad.xcodeproj`. `xcodebuild -project MusicLibraryPad.xcodeproj -list` now reports the expected three targets and three schemes. This is project bookkeeping only; no SwiftUI redesign or product behavior changed.

**Audit exit verification (12 August 2026):** the complete debug and release Swift suites pass (83 tests in 8 suites), the release Swift package build passes, `xcodegen generate` is clean, `xcodebuild -project MusicLibraryPad.xcodeproj -list` reports the expected targets and schemes, a real Release iOS Simulator Xcode build succeeds, the Mac app packaging script succeeds, and `git diff --check` is clean. The final local error-path review found no new correctness issue: remaining best-effort `try?` uses are limited to cleanup, optional metadata/artwork fallbacks, or local UI-state persistence; the constant MusicBrainz URL construction does not depend on user input. The known AVFoundation `stringValue` deprecation is non-blocking and deferred as maintenance. No catalogue, source-media, or user Application Support data was changed, and no visual redesign work started.

## 1. Recommendation

Build this as a **local-first macOS music catalog and lossless player**, with iPad support designed in from the start. Treat Android, network sync, AI cover recognition, and AI music generation as later modules.

The idea is sound. The risk is scope: the current requirements combine a cataloguing system, metadata editor, file scanner, high-quality player, multi-device service, lyrics client, image-recognition tool, and generative-music studio. Trying to deliver all of them together would delay the useful part and make data loss more likely.

The first useful release should do five things extremely well:

1. Catalogue physical releases and their locations.
2. Scan digital music without altering the files.
3. Match and correct metadata with human confirmation.
4. Search the combined library.
5. Reliably play local lossless files.

### One album profile in the interface

The user sees one album profile for both physical and digital availability. Its header shows simple derived indicators:

- `CD ✓` when the album's physical-CD field is enabled;
- `Digital ✓` when at least one playable digital asset is recorded.

The same profile contains the title, edition label, artists, artwork, release information, and track list. The physical location appears in a **Physical** section, while folder, format, sample rate, bit depth, and availability appear in a **Digital** section. If only one form exists, the other indicator is unticked and its section offers an add/import action.

The CD tick is a field on the album. Digital availability is calculated from its track files so it cannot become stale. Internally, digital availability has richer states: `none`, `complete`, `partial`, `offline`, and `broken`. The normal profile still shows a simple tick, with a warning when the digital copy is incomplete or unavailable.

## 2. Product decisions to make before coding

### Recommended decisions

- **Primary platforms:** macOS 26.5+ first, followed by a read-only iPadOS client. Android remains a later read-only option. The current development machine is Apple silicon with macOS 26.5.2 and Xcode 26.6.
- **Media ownership:** audio remains in the user's existing folders or NAS; the app stores references and metadata, not a second hidden copy.
- **Offline behaviour:** browsing and playback work without internet. Online services enhance metadata but are not required to use the library.
- **Editing safety:** scans and online matches update the app's database first. Writing tags back into audio files is a separate, explicit action with preview and backup.
- **Canonical metadata source:** MusicBrainz first, Cover Art Archive for artwork, embedded tags as the initial fallback, and AcoustID/Chromaprint for difficult audio identification.
- **Sync and ownership:** the Mac is the only catalogue writer and holds the authoritative SQLite database. iPad and Android are read-only clients that download versioned, consistent snapshots from the NAS. They never upload catalogue edits.
- **Read-only audio access:** companion clients use SMB to access NAS audio through device-local, user-selected root mappings.
- **Publication:** publishing is available manually and automatically after a debounced catalogue change and on orderly app quit. Clients check the published manifest's modification date at launch, then compare its revision before downloading.
- **AI:** keep provider access behind protocols so MiniMax can be replaced. Never put API keys in source code; store them in Keychain or use a small server-side proxy.

### Confirmed database ownership model

The Mac is the sole writer. This removes multi-device edit conflicts and avoids the need for PostgreSQL or a complex bidirectional synchronization service.

Do **not** put the Mac's live SQLite database on a NAS or allow clients to open it over SMB. Network interruptions can corrupt a live database, and copying only the main file can omit active SQLite WAL data. Instead:

1. The Mac keeps the live database locally.
2. After an explicit publish, a debounced successful write batch, or orderly app quit, the Mac uses SQLite's backup mechanism to create a consistent snapshot.
3. The Mac packages the snapshot with a manifest containing schema version, catalogue revision, creation date, database size, and SHA-256 checksum.
4. It writes the package to a temporary NAS filename, verifies it, and atomically renames it as the current published snapshot.
5. Read-only clients check the small manifest's modification date when launched and periodically while active. If it is newer than the last observed manifest, they fetch it and compare revision/schema/checksum metadata.
6. When the revision is newer, a client downloads to a temporary local file, verifies size/checksum and schema compatibility, then atomically replaces its local read-only copy.
7. If the NAS is unavailable or a download fails, the client continues using its last verified local snapshot.

Each client therefore reads its own local SQLite copy. The NAS distributes snapshots; it does not serve a live shared database.

## 3. Correct domain model

Use one album profile for each edition or pressing the user wants to catalogue. For example, the Japanese pressing, the 1980 release, and a remaster are separate album profiles even if they share the same musical title.

The core concepts are:

- **Album:** one specific edition/profile, containing title, user-editable edition label, release year, country/region, label, catalogue number, barcode, remaster year, notes, `hasCD`, and a structured physical-location reference.
- **Disc/medium:** disc 1, disc 2, SACD layer, and so on.
- **Recording/track:** the recorded performance and its position on a release.
- **Contributor:** artist, album artist, composer, conductor, orchestra, soloist, remixer, etc.
- **Digital asset:** a specific audio file, with format, codec, sample rate, bit depth, channels, duration, file size, and availability.
- **Box set:** a named physical container with its own artwork, edition information, physical location, and notes.
- **Box-set membership:** an ordered link between a box set and its album profiles.
- **Physical location:** a reusable hierarchy such as `Living Room > Cabinet A > Shelf 2`, with an optional free-text note.
- **Storage root:** a user-selected folder or NAS share and its persistent access bookmark.
- **Playlist and playlist item:** an ordered list referring to recordings or digital assets.
- **Import batch and candidate:** persistent scan results with states such as `unreviewed`, `matched`, `needsReview`, `confirmed`, `skipped`, and `failed`.
- **External identifier:** MusicBrainz IDs, barcode, ISRC, AcoustID, Discogs ID if later supported, and provider provenance.
- **Artwork and lyrics:** separate records with source, language, rights/provenance, confidence, and user-selected status.
- **Generated work:** prompt, provider/model, generation parameters, date, rights notes, and one or more produced digital assets.

### Edition labels

`editionLabel` is a short, user-editable display qualifier, for example:

- `Japan version`
- `1980 pressing`
- `2011 remaster`
- `Hong Kong edition`
- `SACD`

Structured fields such as release year, country, label, catalogue number, and remaster year remain separate so they can be searched and sorted. The free-text edition label is what distinguishes similar albums in lists, for example `Kind of Blue — Japan 1980 pressing`. The user may leave it blank for an ordinary edition.

### Box sets

A box set groups several album profiles without merging their track lists. It owns the physical location for all member albums. A member album displays `In: [Box Set Name]` and inherits that box's location; it does not have an independent physical location while it belongs to the box. Albums are ordered inside the box using a sequence number.

Removing an album from a box does not delete it. The app asks for its new standalone physical location. Deleting a box is blocked until the user chooses whether to keep its member albums as standalone records.

This model supports physical-only, digital-only, and both in one album profile, distinct profiles for different editions, and multiple digital rips. A separate physical-copy table is deliberately omitted because the current requirement allows one physical instance per album profile.

### Multi-disc albums versus box sets

- A multi-disc edition of one album is one album profile containing several discs.
- A box containing independently named albums is one box-set profile containing several album profiles.
- An anthology with one continuous title may remain one multi-disc album instead of being divided artificially.
- The confirmation screen lets the user correct an automatic classification before saving.

### Classical music fields

Classical music cannot be represented reliably by only artist, album, and song title. Include work, movement number/name, composer, conductor, ensemble, soloists, opus/catalogue number, and recording date/location. Contributors need roles and must be many-to-many.

## 4. Proposed technical architecture

### Client

- SwiftUI app with macOS as the first target.
- Shared Swift packages for `Domain`, `Persistence`, `Metadata`, `FileScanning`, `Playback`, and `Networking`; UI code stays platform-specific where needed.
- Local SQLite persistence behind repository protocols. GRDB is a good implementation candidate because it exposes SQLite clearly and supports migrations; the domain layer should not depend directly on it.
- Structured concurrency for scans and metadata calls. Scanning must be cancellable, resumable, and bounded so a large library does not freeze the UI.
- App Sandbox access using security-scoped bookmarks for user-selected roots.
- Keychain for API credentials.

### Audio pipeline

- AVAudioEngine + AVAudioPlayerNode for local files, queueing, seeking, gapless preparation, and output-device handling.
- Preserve the source format where the selected hardware permits it. Display source format and actual output format so “lossless” and “bit-perfect” are not confused.
- Reconfigure carefully when tracks have different sample rates; add an optional exclusive/hog-mode experiment only after normal playback is stable.
- Support FLAC, ALAC, WAV, AIFF, AAC, and MP3 according to what the platform decoder accepts; validate actual formats with fixtures rather than assuming by extension.
- Persist the queue and playback position. Initial controls: play/pause, seek, previous, next, repeat off/all/one, shuffle, volume, and output device status.

“Highest quality” should mean no unnecessary transcoding or DSP, correct sample-rate handling, and a transparent signal path. It cannot guarantee bit-perfect output for every DAC and system configuration.

### Metadata pipeline

1. Read filenames, folders, embedded tags, duration, audio properties, and embedded artwork.
2. Group files using disc/album IDs and tags—not folder name alone. Split a folder when album identity differs.
3. Generate candidate releases and confidence scores.
4. Search MusicBrainz and artwork services with caching and rate limiting.
5. Use audio fingerprints for ambiguous or poorly tagged files.
6. Show a side-by-side review: current value, proposed value, source, and confidence.
7. Save confirmed corrections to the database overlay.
8. Offer “write tags to files” later as an explicit batch operation with dry run, conflict report, backup, and rollback log.

Never silently rewrite original music files after an online match.

### File identity and relocation

The implementation sequence and evidence requirements for manual moved-folder
recovery are specified in [FOLDER_RECOVERY_PLAN.md](FOLDER_RECOVERY_PLAN.md).
Its next slice is a read-only replacement preview; whole-root apply remains a
separate deferred slice. Same-path Renew Access must not be widened into relocation.

FR1 foundation (10 November 2026): the root-scoped reference manifest now captures
root state, bookmark digest, revision, expected hashes and asset/track/CUE links in
a read-only transaction. Pure preflight groups identical relative paths and flags
unsafe paths, incomplete hashes and contradictory evidence. It performs no file
reads or catalogue changes. Next: cancellable candidate-file verification with
containment/stability checks; replacement UI and all path writes remain pending.

FR1 verifier backend (10 November 2026): explicit read-only verification now uses
an anchored directory descriptor, rejects referenced symlinks, hashes regular
files off-main in bounded chunks, detects file/root replacement and propagates
cancellation without returning a partial report. Outcomes retain the original
manifest and reference groups. Caller-owned permission, catalogue staleness and
cooperative cancellation during blocked NAS calls remain explicit boundaries.
Preview orchestration (11 November 2026): explicit Verify now owns balanced folder
permission, coalesced progress, cancellation draining and selection-generation
guards. A full manifest recheck distinguishes unchanged versus historical
changed/unavailable results, including hash changes without a revision increment.
Next: replacement-folder selection/progress/results UI; no root update/apply
action is included. Native permission grants and NAS acceptance remain pending.

FR1 UI (11 November 2026, 0.71): unavailable Music Folders now expose a read-only
replacement preview with inert selection, explicit Verify, progress/cancellation,
grouped outcomes and expandable hashes. Historical catalogue results and empty
references have distinct guidance; Close cancels without changing the root.
Compact light-mode picker/empty-result acceptance passed with a disposable folder.
Synthetic mixed-result/slow-progress fixtures now cover all eight outcomes,
changed/unavailable rechecks and failure/retry. Compact dark native acceptance
passed cancellation draining, superseding selection and Return/Escape, with
balanced temporary access. Disposable real-file/picker integration now passed in
light mode with real SQLite manifests, full hashing and symlink refusal. Integrity
confirmed unchanged fixture state after repeated verification. Version 0.72 adds
contextual per-file hash disclosure labels/identifiers, explicit hash-reference
labels and semantic result/file headings. Native accessibility-tree checks and
Return/Escape passed. Tab traversal remains unverified with host full keyboard
access reported off; no system preference was changed. Full spoken VoiceOver,
NAS/remount and FR2 writes stay open. Next independent R8 slice: audit recovery
writer admission across scans/edits before considering broader exclusion changes.

R8 recovery admission audit (13 November 2026): source review confirms ordinary
edits, scans, metadata/fingerprint workers and database readers do not join the
transfer queue's recovery boundary. Archive revision/SQLite/artwork capture also
spans separate steps. The [writer-admission audit](RECOVERY_WRITER_ADMISSION_AUDIT.md)
records evidence, inferred race consequences and deterministic regression design;
no race fix or live corruption is claimed. Next RA1: isolated admission state
machine and lease/drain/cancellation tests, before integrating LibraryStore uses.
Current app stays 0.72; global exclusion and FR2 remain unimplemented.

RA1 coordinator checkpoint (13 November 2026): an internal main-actor primitive
now implements scoped shared uses, FIFO exclusive reservation/drain, cancelled
waiter removal, safe running-body lifetime and fail-closed review state. Explicit
nested contexts expire at scope end and refuse cross-coordinator use. Isolated
tests cover these mechanics; LibraryStore does not use the primitive yet.
Next RA2: inventory and context-taking helper foundation, then an ordinary
read/edit migration slice before background users and maintenance integration.
Do not claim current race gaps are fixed or introduce FR2 association writes.

RA2 first integration (13 November 2026): LibraryStore now owns the coordinator
and captures its database inside a scoped helper for migrated use cases. Public
reload/search, album update and disc/track reads retain ownership through their
work; nested refresh/search reuses context. Temporary tests cover drain, refusal,
cancellation and failure behavior. The [migration inventory](CATALOGUE_USE_MIGRATION.md)
accounts for all 125 public declarations in LibraryStore.swift and marks the five
scoped methods. Next: ordinary album/detail CRUD and direct readers; background
workers/artwork and queued maintenance remain later integration boundaries.
No production maintenance reservation, global exclusion or FR2 write is enabled.

RA2 detail checkpoint (20 November 2026). Disc, track, alternate-title and
contributor operations now bring scoped coverage to 25 LibraryStore entry points.
The next slice covers box sets, album placement and locations. Production recovery
admission depends on completing the remaining catalogue and artwork migrations.

RA2 placement checkpoint. Box-set lifecycle, album placement and location edits
and reads bring scoped coverage to 38 LibraryStore declarations. Playlist edits
and direct playlist readers are the next migration slice.

RA2 playlist checkpoint. Playlist edits and the direct item reader bring scoped
coverage to 50 LibraryStore declarations. The next slice covers album lifecycle
edits, lyrics and embedded metadata reads.

RA2 album lifecycle and lyrics checkpoint. Album deletion and restoration,
lyrics reads and edits, and embedded metadata reads bring scoped coverage to
58 LibraryStore declarations. Playback queries and resolution come next.

RA2 playback checkpoint. Playback queries and URL resolution, including their
root access refresh, bring scoped coverage to 66 LibraryStore declarations.
Remaining root operations and library health refresh come next.

RA2 storage root checkpoint. Storage root edits, folder recovery manifest reads
and library health refresh bring the total to 73 scoped LibraryStore declarations.
Asset fingerprint verification comes next.

RA2 fingerprint checkpoint. Verification holds catalogue admission through the
hash worker, result writes and reload, bringing coverage to 74 declarations.
Import scan lifetime comes next.

RA2 import scan checkpoint. Start and retry transfer admission to a completion
task that waits for scan finalization and publication, bringing coverage to 77
declarations. Import metadata analysis and direct review readers come next.

RA2 import review checkpoint. Import metadata analysis and direct review reads
bring coverage to 84 scoped LibraryStore declarations. Proposal decisions and
composite preview come next.

RA2 proposal checkpoint. Proposal decisions and composite preview bring
coverage to 88 scoped LibraryStore declarations. External metadata selection
writes and their managed artwork work follow that checkpoint.

RA2 external metadata checkpoint. Import selection save and application bring
coverage to 90 scoped LibraryStore declarations. Application holds admission
through the optional provider artwork download, copy, registration and reload.
Album creation and explicit artwork import and migration follow that checkpoint.

RA2 album artwork checkpoint. Album creation and explicit artwork import and
migration bring coverage to 93 scoped LibraryStore declarations. They hold
admission through managed file work and refresh.

RA2 missing-asset and relink checkpoint. Explicit decisions and relink review
bring coverage to 98 scoped LibraryStore declarations. Root and availability
refresh reuse the relink context.

RA2 previews and exports checkpoint. Cleanup preview, FLAC tag-write preview
and JSON and CSV exports bring coverage to 102 scoped LibraryStore declarations.

RA2 queued capture checkpoint. Snapshot serialization and the detached master
backup use catalogue admission after their transfer queue turn. Coverage is
106 scoped LibraryStore declarations.

RA2 complete archive checkpoint. Complete exports and local recovery archive
capture drain ordinary users inside their transfer queue turn. The copied
database supplies the manifest revision and artwork path mappings. Coverage is
107 scoped LibraryStore declarations.

RA2 cleanup checkpoint. Cleanup holds exclusive admission from recovery
archive capture and verification through the removal transaction and catalogue
refresh. Coverage is 108 scoped LibraryStore declarations.

RA2 reset checkpoint. Exact-confirmation reset retains exclusive admission
through archive verification, artwork handling, commit or rollback, and
refresh. Coverage is 109 scoped declarations.

RA2 complete restore checkpoint. Complete archive restore drains ordinary users
after staging and retains admission through verified recovery capture,
installation or rollback, and final refresh. Coverage is 110 scoped declarations.
Database-only restore follows the same scope in the next checkpoint.

RA2 database-only restore checkpoint. Restore verifies a staged backup, then
drains ordinary users and holds admission through previous database retention,
installation or rollback, and final refresh. Coverage is 111 scoped declarations.
RA3 installation identity checkpoint. Reset, successful restore, and
incomplete rollback invalidate Mac catalogue routes and review drafts. Import
attachment refuses a preview from an earlier installation even at the same
revision.

RA3 deferred actions checkpoint. MusicBrainz import review, physical entry,
relink confirmation and mutating file pickers carry their installation identity
to the admitted write.

RA3 Settings approvals checkpoint. Permanent removal, cleanup, reset and
both restores carry the installation identity from review to execution.
Queued destructive requests recheck it when their turn starts.

RA3 FLAC checkpoint. Explicit write-back requires the preview's installation
identity and holds admission through backup, replacement and journal completion.

RA4 master backup checkpoint. The captured SQLite payload supplies the backup
filename and manifest revision even if the live catalogue changes around
capture.

RA4 SQLite replacement checkpoint. Both restore paths require a successful
truncate checkpoint and acknowledged close before file replacement. Blocked
checkpoints preserve the live catalogue, and retained closed actors refuse
subsequent access.

RA4 Mac feedback checkpoint. The window distinguishes catalogue drain,
exclusive maintenance and review-required recovery. Settings labels an
active transfer that is waiting for catalogue operations accordingly.
RA4 shared snapshot checkpoint. A restored catalogue can republish at the
same or an earlier SQLite revision. Share manifests advance independently
of the captured revision, and the companion detects updates by publication
order. Published JSON uses the companion v1 schema version.

Companion source-switch checkpoint. A verified snapshot from another share
can replace the cache at a lower or equal publication number. The cache
retains its previous verified catalogue until the replacement passes checksum
and schema checks.

Companion cache repair checkpoint. Manual refresh can replace a missing or
damaged local payload from the same publication if the checksum agrees with
the active manifest.

Companion cache retention checkpoint. A verified activation keeps the
active local payload and reclaims obsolete snapshot files. Failed refreshes
leave the cache available for offline browsing.

Companion refresh runs in the background and shows progress. Browsing
continues with the verified local catalogue until a replacement is ready.
Refresh and sharing-folder selection are disabled during an active refresh.

The companion opens its verified catalogue before reopening the saved
sharing folder. If the folder is unavailable, the user can reconnect and
retry or choose the folder again while continuing to browse offline.

Companion playback shows which saved music folders are offline. Folder
checks run in the background. Reconnect and use **Check Playback Folders**,
or choose a new folder for the same published root ID.

Companion playback opens and prepares audio in the background. While a
track opens, browsing and the current track remain available. Cancelling
prevents the requested track from playing after the open returns.

When the companion player reports an interruption, the app keeps the last
usable playhead for retry and rechecks playback folders. A completed track
clears its saved position on the iPad.

The iPad playback-folder picker uses the Mac's published folder names.
Legacy snapshots offer choices derived from the tracks' published root
references. The listener selects a folder for each root directly in the app.

The iPad opens to Albums. Settings holds sharing, playback folders, and
device-local activity. The album screen keeps search, favourites, recently
played albums, and a compact update action when a newer snapshot is found.

The companion shows and searches the Mac's ordered album artist credit.
Earlier snapshots continue to browse with their available metadata.

Store more than an absolute path:

- storage-root ID plus relative path;
- volume identity and file resource identifier where available;
- file size, modification time, duration, and audio properties;
- a fast fingerprint or content hash for recovery/deduplication;
- security-scoped bookmark for selected roots.

When a file is unavailable, check whether the root is offline before declaring it missing. Relinking a moved root should repair all descendant paths at once. For individual moved files, search within selected roots by fingerprint/signature and ask the user before changing the link.

### Future read-only distribution service

When the Mac version is stable, add:

- a snapshot publisher in the Mac app using SQLite's online-backup mechanism;
- a versioned manifest and checksum validation;
- SMB-based snapshot download on the trusted local network;
- a local snapshot cache on every client, with atomic replacement and rollback to the last valid version;
- client schema-version checks so an older app never opens an incompatible snapshot;
- artwork thumbnails alongside the snapshot; original audio stays on the NAS unless remote streaming is intentionally built.

Because clients are read-only, there is no outbox, record merge, conflict resolution, or client-to-server database upload.

### Core interaction workflows

#### Unified Add Album

One **Add Album** command offers several starting methods:

1. Scan a barcode.
2. Take or import a cover photograph.
3. Search by artist and title.
4. Scan a digital folder.
5. Enter information manually.

Every method leads to the same confirmation screen: choose the matching edition, compare metadata, edit the edition label, enable CD and select a location or box set, attach digital files, then confirm.

On Mac, the Albums toolbar's **Add Physical Album** command opens one complete manual entry form. It records edition metadata, multiple contributor credits with roles, CD availability, a required structured location/box-set/explicit-unknown choice, physical and catalogue notes, rating, and favourite state without creating digital assets. Exact existing contributor names are reused case-insensitively, and the album, any new contributors, their role links, and an explicitly selected MusicBrainz front cover are committed atomically. The resulting catalogue record is intentionally not playable until digital audio is attached later. Local artwork and manual disc/track details remain available from Album Detail after creation.

When a digital scan resembles an existing album, the app explicitly offers **Attach to Existing Album** or **Create Another Edition**. It never merges editions silently.

#### Resumable Import Inbox

All scanned candidates are persisted before review. Inbox states are `needsConfirmation`, `possibleMatch`, `missingInformation`, `confirmed`, `ignored`, and `failed`. The user can confirm albums individually or in batches, close the app, and continue later without repeating the scan.

#### Metadata comparison

Before accepting an online result, show existing and suggested values side by side with source and confidence. The user may accept the complete proposal or selected fields only. Rejected values remain unchanged, and no source audio file is rewritten during this step.

#### Box-set entry

Create or find the box, assign its physical location once, add or scan its member albums, arrange them in box order, and confirm members individually or in batches. Members inherit the box location.

#### Search and aliases

Store alternate, translated, original-language, and romanized titles as searchable aliases. Search covers album title, edition label, alias, track, contributor, barcode, catalogue number, box-set name, and physical location.

### Mac visual design direction (reviewed 12 August 2026)

Historical first-pass direction. For new UI work, section 12 takes precedence, including where it changes navigation, editing, entry, and review workflows. Do not reproduce the old screens simply because their implementation checkpoints say complete.

The catalogue and player workflow is now solid enough to receive a deliberate visual pass. The next Mac UI direction is **artwork-first, icon-led, and progressively disclosed**: show the information needed for the current decision, keep advanced/raw details available behind an obvious control, and replace repeated explanatory paragraphs with artwork, badges, concise labels, and familiar controls. This is a presentation workstream; it does not change database ownership, scan semantics, explicit metadata approval, tag-write safety, or NAS publication rules.

The direction is based on the platform patterns we reviewed: macOS expects resizable windows and customizable toolbars; Apple recommends sidebars for primary navigation, image-based collections for visual content, disclosure controls for advanced information, and familiar symbols with labels/tooltips for actions. Music's MiniPlayer demonstrates a persistent compact player with artwork, progress, lyrics, and queue access. Roon and MusicBrainz Picard provide useful reference patterns for artwork-rich album browsing, direct track play, candidate identification, and side-by-side metadata/cover comparison. References: [Apple Designing for macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos/), [Apple Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars), [Apple Collections](https://developer.apple.com/design/human-interface-guidelines/collections), [Apple Disclosure Controls](https://developer.apple.com/design/human-interface-guidelines/disclosure-controls), [Apple Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons), [Apple Music MiniPlayer](https://support.apple.com/guide/music/use-music-miniplayer-mus71d7dcfce/mac), [Roon albums](https://help.roonlabs.com/portal/en/kb/articles/albums), and [Picard's main screen](https://picard-docs.musicbrainz.org/en/latest/getting_started/screen_main.html).

#### Information architecture

- **Library:** Albums, Contributors, and Box Sets remain the primary browsing destinations.
- **Review:** Library Changes is a review queue for new, missing, duplicate, and failed scan work. It shows the latest result per registered root; it is not a permanent list of every historical path scan. Root registration, source scope, rescan, and access permissions belong in Settings.
- **Play:** Playlists remains a focused destination for saved ordered collections.
- **Settings:** group Music Folders, snapshot/master-backup controls, Library Health, export, activity history, and advanced diagnostics into clearly separated sections. Keep destructive/recovery actions visually distinct.

#### Albums home

- Default to an artwork grid for visual recognition, with a list toggle for dense catalogue work and accessibility.
- Keep a prominent search field and a compact source filter: **All Music**, **This Mac Only**, and **NAS / iPad Music**. The selected filter must be visible and survive navigation; an album with both kinds of assets appears in both scoped views.
- Each card/list row shows artwork, album title, artist, edition label/year, CD and Digital badges, source badge(s), and a small health indicator when a file/artwork/review issue exists. Do not make the user open the detail view to understand why an album is unavailable.
- Keep sorting and secondary filters in a toolbar/menu rather than consuming permanent screen space. Empty states should show one useful illustration/icon, the reason, and one next action.

#### Album detail

- Lead with a compact artwork header containing title, edition label, artist, release/edition badges, CD/Digital availability, physical location, and the primary Play action.
- Use tabs or a segmented control for **Overview**, **Tracks**, **Files**, **Credits**, and **Notes & History**. Tracks is the default when the user entered from an album card; Overview is the default for a newly created record.
- Keep the normal track list clean: title, number, duration, play, add-to-playlist, lyrics, and a compact health/format indicator. Put raw embedded tags, technical audio fields, provenance, file identity, and repair controls in Files or an expandable Details section.
- Artwork roles (front/back/booklet/disc) stay accessible from the artwork header, with a clear selected-front state and an explicit managed/legacy status.

#### Library Changes and MusicBrainz review

- Render each release proposal as a compact horizontal card: artwork at the leading edge; title, artist, source/provenance, confidence, disc/file summary, and creation status in the middle; the state-appropriate actions at the trailing edge. Keep **Search MusicBrainz…**, **Create New Edition** or **Attach to Existing Edition…**, and **Dismiss** visually ordered by importance. Creation and attachment are the approval decisions; do not require a redundant **Approve for Later** click.
- Keep raw tag dumps and long paths collapsed under **Technical details**. The card must still expose enough title/artist/file information to distinguish candidates without opening a modal.
- Make MusicBrainz Lookup a genuinely resizable review workspace. Keep candidate releases in a left pane and the selected candidate in a right pane. The right pane shows imported artwork beside MusicBrainz artwork, a concise field comparison, and a two-column track comparison with counts and clear mismatch highlighting. Download-cover-art remains a separate, explicit JPEG action.
- Preserve the existing safety language: lookup is user-triggered, audio is never uploaded by default, the preview changes nothing, and only the selected fields/release are applied after explicit confirmation.

#### Player

- Keep a persistent MiniPlayer, led by artwork and title/artist/source rather than a wall of text. It contains play/pause, previous/next, progress, volume, queue, shuffle, repeat, lyrics, and stop using familiar symbols with labels or tooltips where the symbol is not self-evident.
- Selected shuffle/repeat states must be visually unambiguous (tint/background plus accessible label), and the current source (This Mac/NAS) must be visible before playback starts.
- The expanded Now Playing view may reveal codec, sample rate, bit depth, channels, output format, queue, lyrics, and file path. Keep those details out of the compact bar unless the user asks for them.

#### Visual system and guardrails

- Use SF Symbols or another native symbol set consistently; pair an icon with a short label for destructive, ambiguous, or high-impact actions and provide macOS tooltips/accessibility labels for icon-only controls.
- Prefer one clear primary action per surface, restrained secondary actions, consistent status colors, and shared artwork placeholders/loading/error states. Keep loading states local to the artwork or candidate that is loading.
- Do not hide safety-critical state behind color alone. Offline, missing, pending, proposed, approved, and destructive states need text or accessible labels in addition to tint.
- Do not redesign by adding automatic network lookup, automatic metadata mutation, source-file writes, or client-side catalogue edits. Visual changes must leave the existing persistence and review invariants intact.

### Maintenance, safety, and portability

- **Library Health:** show missing files, offline roots, partial digital albums, duplicate assets, missing artwork, suspicious track counts, candidates awaiting review, failed imports, and unpublished Mac changes.
- **Publish status:** show the current catalogue revision, last successful NAS publication time, and number of unpublished changes.
- **Snapshot recovery:** retain several older verified snapshots on the NAS so a bad publication or incompatible client can be rolled back.
- **Recently Deleted:** soft-delete albums and box sets for a retention period before permanent removal.
- **Edit history:** record important metadata changes with time, old value, new value, and source; support undo where safe.
- **Artwork roles:** support front, back, booklet, tray, disc, and other images with source/provenance.
- **Personal organisation:** support album notes, personal tags, favourites, and ratings. Play statistics are optional and can be deferred.
- **Open export:** provide documented CSV and JSON exports in addition to the restorable database backup.
- **Offline playlists:** playlist membership remains valid when its files or storage root are temporarily offline.
- **Digital origin:** record whether an asset is a CD rip, download, high-resolution release, other local file, or AI-generated output.
- **Duplicate detection:** use content hashes or audio fingerprints in addition to paths and filenames.

iPad cannot use an arbitrary Mac/NAS path as though it were local. It selects its SMB music root through the system UI and maintains a device-local mapping to the published storage-root ID. Catalogue snapshot download remains independent of whether the SMB music root is available.

## 5. Delivery roadmap

The estimates below assume one developer using Codex, working part-time to steady full-time, and include tests and polish. They are planning ranges, not promises.

### Visual implementation workstream (Mac-first, after the current logic baseline)

This workstream runs across the existing phases; it is not a new persistence or synchronization phase. Each slice must be implemented without changing the catalogue contract, then checked on a real Mac window at narrow and wide sizes.

**Implementation checkpoint (13 August 2026):** the planned Mac presentation slices are implemented. The sidebar is grouped by Library, Organize, Review, and Settings; Albums has artwork grid/list presentations, persistent source/favourite/sort controls, batched selected-front-artwork lookup, and an artwork-led detail hero with Play and Shuffle actions. The persistent player shows title/source-format context, elapsed and total time, seek progress, transport, visible shuffle/repeat state, volume, and stop. Artwork decoding is performed away from the main actor. Library Changes has icon/status root rows, a compact scan metric dashboard, one prominent combined Rescan and Review action, artwork-led proposal cards, and collapsed raw candidate tags. Playlists have an artwork-style header, track count, Play Playlist action, and direct-play/reorder/remove rows. Settings uses the wide detail workspace for Catalogue, Music Folders, and Library Health status cards plus icon-led sections. Section-specific empty states and compact Library Changes rows remain legible at the packaged app's minimum practical window size. Browsing these surfaces does not change the catalogue. Automated accessibility labels remain in place; real-window visual checks cover Albums, Library Changes, Playlists, and Settings.

**Implementation checkpoint (23 August 2026):** the packaged Mac app has a repository-owned 1024-pixel application icon and generated `.icns`, bundle version 0.2 (build 2), and packaging support that embeds the icon in `Contents/Resources`. Library Changes removes the redundant approve-then-create sequence: direct creation and attachment accept proposed or legacy-approved rows and commit approval plus the selected catalogue result atomically. Playback file opening, DSF conversion, player construction, and preparation run on a serial user-initiated loader; the MiniPlayer reports the selected title while loading and a generation guard prevents an older slow NAS request from starting after a newer selection. The full Swift suite passes 87 tests in 8 suites.

**Implementation checkpoint (23 August 2026, DSF cache controls):** Settings now presents DSF playback-cache usage and file count, a 2–100 GiB maximum-size control with a 10 GiB default, and a confirmed Clear DSF Cache action. Completed conversions are retained for faster replay and trimmed least-recently-used when the budget is exceeded; lowering the limit trims immediately. Current playback, in-progress conversions, and every source DSF are protected. Playback is briefly held while a destructive cache-maintenance operation is active. The sequentially packaged Mac build for this checkpoint is 0.4 (build 5).

The cache slice adds isolated LRU, clear/protection, conversion, and preference-range coverage; the full rebuilt baseline passes 90 tests in 8 suites.

**Implementation checkpoint (30 August 2026, catalogue maintenance):** Settings adds preview-first safe cleanup, portable complete archive export/restore, and a separate typed-confirm catalogue reset. Cleanup is limited to superseded terminal scan history, genuinely uncredited contributors, and unused physical-location nodes, and it creates a complete local recovery archive first. The archive combines a consistent SQLite backup and all app-managed artwork with byte counts and SHA-256 checksums; restore verifies/stages the whole package, remaps exact recorded artwork paths, and retains rollback data until reopen succeeds. Reset preserves registered music roots and never touches source media. Debug and release suites pass 101 tests in 9 suites; the signed sequential delivery is version 0.8 (build 9), installed at `/Applications/Music Library.app`, and its executable matches the packaged build byte-for-byte.

1. **Visual foundation:** make the three-column shell, sidebar, toolbars, cards, empty states, status badges, artwork placeholders, loading/error states, and window sizing/resizing behavior consistent. Add the All/This Mac/NAS source filter to the Albums home and make the active scope obvious.
2. **Artwork-led library:** add the Albums grid/list toggle, compact artwork cards, concise edition/source/health badges, sorting controls, and the artwork-first album detail header. Move raw tags and technical metadata behind Files/Details disclosure without removing the existing verification actions.
3. **Review workspace:** reshape Library Changes proposal rows into artwork/title/provenance/action cards and make MusicBrainz Lookup a resizable candidate-and-comparison workspace with imported/remote artwork, field comparison, track comparison, and explicit cover download. Keep scan/review actions and approval semantics unchanged.
4. **Playback presentation:** refine the persistent MiniPlayer and expanded Now Playing view around artwork, title/artist/source, familiar transport icons, visible selected shuffle/repeat states, queue, lyrics, and progressive technical details.
5. **Polish and accessibility:** add tooltips, accessibility labels, keyboard focus/order, text equivalents for status colors, consistent destructive-action treatment, and snapshot/visual regression checks for the major Mac surfaces.

#### Visual workstream exit criteria

- A user can identify an album from artwork and concise badges without opening it, then switch between All Music, This Mac Only, and NAS / iPad Music without losing context.
- A user can resize the MusicBrainz workspace, select candidates from the left pane, compare imported and remote artwork/tracks on the right, and understand which action is safe before accepting it.
- A user can tell at a glance whether playback is local or NAS, whether shuffle/repeat is selected, and what is currently playing; the expanded view still exposes the full technical metadata and lyrics.
- Narrow/wide window checks show no clipped fields, horizontal text walls, or artwork stuck on a previous candidate. Loading/error/empty states are local and understandable.
- UI-only tests and `swift test` pass; no catalogue revision or source-file checksum changes occur from merely browsing, filtering, resizing, or opening a preview.

### Phase 0 — Product spike (3–5 days)

- Confirm 15–30 real sample albums: FLAC, ALAC, WAV/AIFF, multi-disc, compilation, classical, Chinese/Japanese metadata, bad tags, mixed folder, and NAS files.
- The first read-only companion is iPad; Android remains deferred.
- CD ripping is explicitly out of scope. The app imports existing digital files only; reliable ripping, AccurateRip verification, drive offsets, and error correction are not planned.
- Build small spikes for metadata reading, bookmark persistence, MusicBrainz lookup, and FLAC playback.
- Write the schema and migration strategy before building screens.

Exit: technical risks demonstrated on the actual library, not only test MP3s.

### Phase 1 — Catalogue MVP (2–3 weeks)

- App shell and navigation: Albums, Artists/Contributors, Box Sets, Import Inbox, Playlists, Settings.
- Database migrations and repository layer.
- Manual album entry with CD availability, physical location, edition label, structured edition fields, artwork, notes, and multiple discs.
- Box-set creation, ordered album membership, and inherited box location.
- Unified album profile with derived `CD` and `Digital` availability indicators and separate detail sections.
- Unified Add Album entry points and side-by-side metadata confirmation.
- Search by album, track, contributor, catalogue number, barcode, and physical location.
- Search aliases for translated, original-language, and romanized titles.
- MusicBrainz search and a selection/import screen with provenance.
- Recently Deleted, edit history for important changes, and backup/export to documented archive, JSON, and CSV formats.

Exit: the physical collection can be catalogued, found, backed up, and restored.

### Phase 2 — Digital import and review (3–5 weeks)

- Select one or multiple roots and retain access.
- Recursive, cancellable scan with progress, errors, and persistent import batches.
- Parse embedded metadata and audio technical properties.
- Correctly split mixed and multi-disc folders.
- Duplicate detection and unavailable-file state.
- Candidate review that can be stopped and resumed over multiple sessions.
- Import Inbox states, batch confirmation, and attach-to-existing versus create-edition decisions.
- MusicBrainz/AcoustID matching, cover selection, and database-only corrections.
- Root and file relinking workflows.
- Digital availability calculation for complete, partial, offline, and broken albums.
- Library Health view and hash/fingerprint-assisted duplicate detection.

Exit: a large sample can be scanned twice without duplicate records; closing the app mid-review loses no work.

### Phase 3 — Lossless player and playlists (2–4 weeks)

- Playback engine, queue, transport controls, seek, shuffle, and repeat.
- Playlist create/rename/delete/reorder and persistence.
- Gapless transition tests, mixed sample-rate tests, output failure recovery, sleep/wake, and unplugged DAC behaviour.
- Now Playing mini-player and media-key/remote-command integration.
- Show codec, sample rate, bit depth, channels, and actual output format.

Exit: hours-long playback is stable and the queue survives relaunch.

### Phase 4 — Metadata writing and lyrics (2–3 weeks)

- Tag-write preview and a supported-format matrix.
- Backup, transactional batch log, failure recovery, and undo where technically possible.
- Lyrics provider adapter; store synced/plain lyrics, language, instrumental status, and source.
- Manual lyrics import/edit. Do not treat “no lyrics” as an error for classical or instrumental works.

**Phase 4 v1 implementation decision (Mac-first, July 2026):** FLAC Vorbis-comment write-back is supported. WAV+CUE, DSF, AIFF, ALAC, MP3, and every other container remain catalogue-only until each has a separately tested write-back implementation. Every FLAC write is previewed, backed up before mutation, written through a temporary file, re-read for verification, and recorded in a retained JSON batch journal that can restore the untouched originals. Lyrics are stored as manually entered plain or LRC text with language and source. A provider adapter remains deliberately inactive until a lyrics provider and its terms are chosen.

Exit: a deliberately interrupted tag-write operation does not leave the library silently inconsistent.

### Phase 5 — Snapshot distribution and read-only clients (3–6+ weeks)

- Add consistent snapshot publishing and manifest generation to the Mac app.
- Display the catalogue revision, last publication, and unpublished-change count; retain several verified previous snapshots.
- Build launch-time revision checks, verified downloads, atomic local replacement, and offline fallback.
- Build the read-only iPad client first with shared domain/UI components. Android with Room/SQLite remains a later option.
- Hide all editing operations in companion clients and enforce read-only database access at the persistence layer.
- Add SMB root selection and device-local root mappings for iPad audio access; catalogue snapshot download remains independent of SMB audio availability.

Exit: a Mac-published change appears on a client after launch; an interrupted or corrupt download leaves the client's previous snapshot usable; clients cannot modify or upload catalogue data.

### Phase 6 — AI modules (2–5+ weeks each)

- **Cover recognition:** start with Apple's on-device Vision OCR and barcode recognition, then use extracted text/barcode to search the metadata provider. Add a hosted vision model only when local extraction is insufficient. Always present candidates for confirmation.
- **Music generation:** provider protocol, prompt/lyrics editor, job state, cancellation, cost disclosure, result download, provenance, and import into the same digital-asset model.
- Save generated output immediately: MiniMax URL responses can expire. Record provider, exact model, parameters, prompt, rights notes, and a checksum.

Exit: changing provider does not require changing catalogue or player code.

## 6. MVP acceptance tests

- Add a physical-only release and find it by artist, title, barcode, and shelf location.
- Create two editions of the same title and distinguish them by edition label and structured release information.
- Attach digital files later to the same edition's album profile rather than creating a duplicate profile.
- Import a matching folder and deliberately choose between attaching it to an existing profile and creating a separate edition.
- Scan nested folders containing at least 1,000 tracks while keeping the UI responsive.
- Correctly represent a compilation, multi-disc release, and classical box set whose member albums inherit the box location.
- Move a box to a new structured location and verify that every member displays the new inherited location.
- Pause review, quit, relaunch, and continue at the same candidate.
- Re-scan unchanged roots without duplicating assets.
- Disconnect a NAS root: show “storage offline,” not “deleted.” Reconnect and play without manual repair.
- Move a root and relink it once; all contained tracks resolve.
- Play FLAC/ALAC/WAV fixtures, use previous/next/seek/shuffle, and recover after output-device changes.
- Back up the catalogue, delete the test database, restore it, and verify record counts and relationships.
- Export useful catalogue data to both JSON and CSV and verify non-ASCII titles and aliases.
- Soft-delete and restore an album without losing its relationships.
- Reject an incorrect online match without altering the source files.
- Fail a metadata/API request gracefully and allow retry.
- Interrupt a snapshot download and verify that the read-only client retains its previous valid database.

### Visual acceptance additions

- Open Albums at a narrow and wide window size; switch grid/list and All/This Mac/NAS filters; verify artwork, edition labels, CD/Digital/source badges, health indicators, search, and empty states remain legible.
- Open an album and confirm the artwork-led header, primary Play action, concise Tracks view, and Overview/Files/Credits/Notes & History disclosure keep raw tags and technical fields available without overwhelming the default view.
- Open Library Changes and confirm each proposal presents artwork, title, artist, provenance/confidence, file/disc summary, and the state-appropriate actions in one row/card; verify long paths and raw tags are collapsed.
- Open MusicBrainz Lookup, resize the window, select at least three candidates, and verify the imported and MusicBrainz artwork/track lists refresh for each selection. Confirm cover download remains explicit and preview-only until the user accepts it.
- Start playback from a local album and a NAS album; verify the MiniPlayer source badge, artwork, transport controls, progress, queue, lyrics, and visually distinct shuffle/repeat states. Expand Now Playing to inspect technical fields.
- Toggle appearance/contrast or use VoiceOver/accessibility inspection and verify icon controls expose labels, status colors have text equivalents, and destructive actions remain clearly identified.

## 7. Improvements to the original requirements

1. Keep CD availability and physical location directly on the album profile; derive digital availability from its track files.
2. Treat each pressing or edition as a distinct album profile and distinguish it with both a free-text edition label and searchable structured fields.
3. Add box-set grouping with ordered member albums and one inherited physical location.
4. Add barcode, label, catalogue number, country, release date, media format, disc count, condition, purchase information, and notes.
5. Add classical work/movement and contributor-role modelling now; retrofitting it later is painful.
6. Make every automated correction reviewable and record its source.
7. Do not write file metadata during import. Separate catalog corrections from file mutations.
8. Define duplicate rules and backup/restore before importing the real library.
9. Treat network sync and network audio access as different features.
10. Keep CD ripping out of scope; import files created by existing rippers when needed.
11. Treat AI-generated music as ordinary assets plus provenance, not as a second incompatible library.
12. Do not assume MiniMax is the best cover-recognition provider. OCR/barcode plus catalogue search will often be cheaper, faster, and more verifiable.
13. Define privacy: whether album photos/audio may leave the device, retention policy, and whether cloud AI may train on submitted content.
14. Define lyric provenance and provider terms. Generating or redistributing lyrics for existing copyrighted songs has legal and quality risks.

## 8. What not to build initially

- A custom CD ripping engine.
- Direct database access over the internet.
- Audio uploads/sync between every device.
- Automatic file renaming or tag replacement.
- AI recognition as the primary import method.
- AI music generation inside the same first milestone.
- Android UI before the data and sync model is proven.
- DSP, equalizer, loudness normalization, or “audiophile” modes before transparent basic playback is reliable.

## 9. Suggested project structure

```text
MusicLibrary/
  Apps/
    MusicLibraryMac/
    MusicLibraryPad/          # later
  Packages/
    MusicDomain/
    MusicPersistence/
    MusicMetadata/
    MusicFileScanning/
    MusicPlayback/
    MusicServices/
    MusicUIComponents/
  Tests/
    Fixtures/
    IntegrationTests/
  Documentation/
    schema.md
    metadata-sources.md
    supported-formats.md
    backup-and-restore.md
```

## 10. Immediate next step

Start section 12, milestone R0, using the existing app and safe fixtures. Establish connected, native screen compositions for the library, album detail, and physical entry, then implement milestones in dependency order. Do not restart Phase 0, recreate the database, or rebuild completed playback/scanning infrastructure. The canonical operational continuation remains HANDOFF.md.

## 11. Technical references

- Apple AVFoundation: https://developer.apple.com/documentation/avfoundation/
- Apple AVAudioEngine: https://developer.apple.com/documentation/avfaudio/avaudioengine
- Apple sandboxed file access: https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox
- MusicBrainz API: https://musicbrainz.org/doc/MusicBrainz_API
- Cover Art Archive API: https://musicbrainz.org/doc/Cover_Art_Archive/API
- AcoustID web service: https://acoustid.org/webservice
- LRCLIB API: https://www.lrclib.net/docs
- MiniMax music generation: https://platform.minimax.io/docs/api-reference/music-generation

## 12. Whole-app experience redesign — implementation specification

Specification date: 26 September 2026. Status: active implementation; milestones remain.

### 12.0 Implementation status — 27 September 2026

R3 foundation implemented 1 October 2026. The batched catalogue display model, ownership/availability/named-root and measured This Mac filters, artist sort, saved preferences, guarded search, and empty-state actions are available. Complete the remaining R3 acceptance described in the current handoff before marking the entire milestone complete. The earlier R0/R1/R2 implementation summary follows.

R3 search refinement: album queries no longer reload unrelated library state. Clearing search restores the cached catalogue; full catalogue refreshes reapply the latest query without superseded result/error publication. Controlled overlap regressions cover search and refresh independently. Scroll/back restoration and large-library rendering still require the remaining acceptance work.

R3 in-Albums return refinement: a shared retained workspace keeps the native browser mounted behind selected album detail. Back restores the same visible album region in grid/list; hidden browse controls are inactive and excluded from accessibility. Changing global search returns to results. A 240-album native fixture covers the shared container, regular/wide layout, Back, and search. Cross-destination/presentation/relaunch restoration, minimum-width acceptance, and measured performance remain separate acceptance work; this does not mark all R3 complete.

R3 origin-aware navigation refinement: contributor credits, box-set member links, and Settings health links now open albums inside the originating sidebar workspace. Back closes only the album route, retaining the contributor/box selection or Settings category and mounted origin view. Hidden origin controls are disabled; box-set editing toolbar actions are absent while viewing the album. Sidebar changes discard the album route. Native origin-route walkthrough, Locations album browsing, minimum-width checks, and performance acceptance remain outstanding.

R3 synthetic acceptance checkpoint: the real-shell disposable fixture now verifies contributor/box/Settings Back, sidebar route disposal, minimum-width grid/list, long titles, retained search, and empty-state recovery. The safe Debug launcher and fixture startup regression protect against live-catalogue startup. Inactive Add Album toolbar actions were removed, singular result counts corrected, and DSF cache inspection limited to Playback settings. Proceed with R4a's single-workspace physical-entry implementation; retain real-library/NAS performance and deletion-origin fallback as outstanding acceptance, rather than claiming all R3 complete. Locations album browsing stays in R7.

The R0/R1 foundation and R2 refinement are implemented in the Mac target. `LibraryDesignSystem.swift` contains reusable panels, section headers, metadata grids, status pills, the connected album identity header, and the single identity-area Other titles editor. `LibraryDesignPreviews.swift` provides isolated populated, sparse physical-only, browse, and physical-entry fixtures at compact and regular widths; it never starts `LibraryStore` or reads the live catalogue. Album Detail uses a native `ScrollView` reading layout with identity, artwork, primary artist, recorded Other titles, catalogue metadata, credits, tracks, collection notes, and contextual action menus. Albums without variants have no empty Other titles section, with Add Other Title retained in Album Actions. The Mac shell now uses a sidebar plus one workspace with explicit Back actions, and Settings routes to functional category destinations while retaining the existing guarded service actions. R2 adds the explicit read/Organize boundary, hides identity and track mutations outside Organize, and presents selected cover art in a dedicated viewer. The follow-up correction also removed the duplicate Other titles panel below Tracks. The next unfinished work is R3 batched artist and availability summaries.

### 12.1 Purpose, authority, and scope

The user rejected the overall appearance and invited changes to the workflows, not just rearrangement of fields. The goal is a coherent music collection application where identifying, finding, listening to, adding, and organizing albums feel natural.

This section is the controlling redesign specification for the next implementation agent, including Luna. It supersedes earlier UI layout recommendations in this file. It does not supersede IMPLEMENTATION_SPEC.md's safety invariants. Where a planned workflow changes an existing product rule, update the affected technical specification in the same implementation slice.

The current request is to prepare this plan. No app implementation is authorized by this documentation update alone. When the user subsequently requests a build, use the milestone sequence here; do not ask again about routine choices already specified. Do not create or message another chat merely because Luna is mentioned.

Scope levels:

| Level | Included |
|---|---|
| Required Mac redesign | Navigation, library browsing, album identity and other titles, track rows, explicit edit mode, physical entry, import review, player, contributors, locations, box sets, playlists, settings, error/empty/loading states, accessibility |
| Functional enhancements within planned Mac milestones | Artist summaries, accurate availability, release URL/barcode/catalogue lookup, optional MusicBrainz catalogue tracks, duplicate suggestions, playlist track picker, queue view, artwork viewer |
| Later companion milestone | iPad browsing and setup redesign, subject to available snapshot data and a separate implementation/delivery boundary |
| Deferred | Camera barcode scanning, OCR, AcoustID integration, AI, new metadata/lyrics providers, non-FLAC tag writing, automatic merging/relinking, new playback engine/DSP, internet audio sync |

Do not interpret a new button in a design as evidence that its underlying service already exists.

### 12.2 Evidence and problems to solve

Review basis: user screenshots plus the source at the version 0.11 baseline. There was no fresh live walkthrough of every screen. Treat actual visual inspection as required evidence during implementation.

1. Album detail is still composed as a grouped form. It displays administrative controls while the user is trying to read or listen.
2. Other titles are called Aliases and appear below tracks, detached from the primary title.
3. The latest hero duplicates cover selection as both an overlay button and a text button, and uses caption-sized single-line fields that can truncate names, catalogue numbers, and locations.
4. Track rows expose about seven actions each. Destructive and infrequent controls compete with playback.
5. The permanent three-column shell constrains both cover browsing and album reading.
6. Album cards/list rows omit the artist; the player uses a generic symbol and technical audio text rather than cover/artist identity.
7. The Settings category list has no selection routing and sits beside a single long page.
8. Physical entry starts with many empty fields; lookup is a nested sheet. Blank contributor rows block submission.
9. MusicBrainz physical-release tracks are preview-only; the current provider flattens tracks into title strings, losing medium boundaries needed for reliable import.
10. Import uses internal concepts such as batches and release proposals prominently. Folder registration, scanning, metadata review, and attachment are distributed across screens.
11. Playlists and box sets expose repeated movement/remove buttons. Empty playlists have no direct track picker.
12. The iPad starts with snapshot configuration, local statistics, and raw root identifiers mixed into browsing.
13. The existing album detail enables playback from catalogue track presence, which is not proof of playable digital assets. The tag-write menu similarly checks discs rather than supported assets.

### 12.3 Experience principles

- Browse first: normal pages display music and collection information. Editing opens a deliberate editor or Organize mode.
- Put related information together: title variants with the title, credits with identity, location with ownership, source paths with Files, restoration with backups.
- Each workspace has one clear primary action and a small set of contextual secondary actions.
- Frequent actions remain visible and labelled. Overflow menus hold secondary actions, not the only way to perform an everyday task.
- Use progressive disclosure for advanced detail, not for basic album identity.
- Browsing remains useful without internet or a connected music root. Availability explains what can be played.
- Save returns the user to the created/edited object. Back returns to the same filters, selection, and scroll position.
- Optional data is genuinely optional. Empty fields do not leave visible holes on reading pages.
- External matching suggests an edition; it never silently equates editions or overwrites corrections.
- Preserve existing safety mechanisms while reducing repeated technical explanation on everyday screens.

### 12.4 Navigation and workspace architecture

Default Mac shell: a sidebar and one main workspace. The player occupies a persistent bottom region when active. A selected album opens inside the main workspace with a visible Back action.

Sidebar:

| Group | Destinations | Behavior |
|---|---|---|
| Library | Albums, Artists & Contributors, Playlists | Main browsing destinations; retain per-destination state |
| Collection | Locations, Box Sets | Physical organization, covers, counts, breadcrumb paths |
| Review | Imports, Library Issues | Badge counts represent actionable work; no badge for normal historical activity |
| Utilities | Settings | Opens real categories; recovery/history live within Settings |

Use “Imports” in UI in place of “Library Changes”; keep existing persistence names if appropriate. Library Issues groups missing files, offline folders, duplicate candidates, and optional missing artwork. Missing artwork is an enhancement suggestion, not the same severity as unavailable music.

The Add Album toolbar menu offers Physical Album and Import Music Folder. Their different workflows can share the same album draft/review components without forcing file import through the physical form.

Use a typed navigation destination with stable IDs for albums, contributors, playlists, locations, box sets, imports, and settings categories. Keep destination history separate from selected sidebar section. Do not allow an old selectedAlbumID to show an unrelated album when switching to another destination with no selection.

Navigation requirements:

- Back preserves library search, filters, sort, grid/list mode, and scroll anchor.
- Going from a location/box/contributor to an album returns to that origin, not always Albums.
- Selecting a search result opens its associated object; deleting it produces an appropriate local empty state.
- Optional split browsing may show a compact album list and detail on wide windows, but is a later refinement, not a prerequisite for the default layout.
- Settings category clicks change actual content. No decorative navigation labels.
- Common keyboard behavior: Command-F focuses search; standard Back navigation works; Escape dismisses transient UI; text-field Space remains text input.
- Use stable IDs for selection and restoration. Async detail results must be ignored if the selected object changes before completion.

### 12.5 Visual system and responsive layout

Use native SwiftUI controls, system text styles, and semantic colors. Album covers provide visual character; avoid arbitrary gradients, decorative dashboards, and a rounded grey container around every group.

Initial design tokens, adjustable after native visual inspection:

| Element | Starting rule |
|---|---|
| Spacing | 4, 8, 12, 16, 24, 32 points; use one consistent rhythm |
| Workspace gutters | 24 points regular, 16 compact |
| Sidebar | Approximately 210–240 points; user-resizable/collapsible |
| Main title | Approximately 28–32 points, semibold; wraps naturally |
| Artist | Approximately 17–20 points, with clear secondary hierarchy |
| Readable metadata | Body/callout size, typically 13–14 points; reserve caption for provenance |
| Cover on album page | Approximately 220–260 points regular, 160–190 compact; preserve aspect ratio |
| Cards | Cover with modest 8–12 point corner radius; subtle or no shadow; title and artist below |
| Track rows | Approximately 40–48 points for ordinary tracks; expand for multiline/classical titles |
| Forms | Labels close to left-aligned input controls; do not separate labels and values across huge widths |
| Player | Approximately 72–88 points high, adapting controls to available width |

At narrow main-content widths (starting breakpoint about 700 points), reflow the album header vertically or use a smaller cover; do not shrink the text until it fits. At wide sizes, cap reading-column width around 1100 points while allowing album grids to use available space. Treat breakpoints as content-based, not device-name checks.

Test at full window sizes around 900×650, 1200×800, and 1600×1000 points. At the smallest size, permit sidebar collapse and vertical scrolling. Sheets must fit the available display; replace the current fixed 900-point lookup minimum with a responsive composition.

Required visual states: light/dark appearance, increased contrast, reduced motion, keyboard focus, selected row, long CJK/Latin titles, missing artwork, sparse metadata, and dense classical credits. Do not rely on color or hover alone. Full essential text must be accessible by wrapping or a clearly available detail view.

### 12.6 Albums library and search

Toolbar: destination title/count, search, filter control, sort, grid/list switch, Add Album. Avoid placing every filter as its own always-visible control.

Card hierarchy:

1. Cover.
2. Album title, up to two visible lines with full accessible text.
3. Primary artist or a justified “Various Artists”/“Artist not recorded” value.
4. Edition/year summary when present.
5. Restrained ownership/availability indicators; explain ambiguous icons through accessible labels and tooltips.

Do not infer “Various Artists” solely because composer and conductor credits both exist. Prefer recorded album-artist credits; when absent, use an explicit display fallback without changing catalogue data.

Filters are independent concepts:

- Ownership: All / Physical / Digital / Both.
- Availability: Any / Available to Play / Unavailable.
- Source: Any / This Mac / named registered music folder.
- Favourite and rating filters are optional refinements.

Do not use publishedAlbumIDs or an “iPad Music” sharing scope as proof that audio is physically on a NAS or currently accessible. Build display/query models from actual root and asset metadata. Physical ownership must respect the existing hasCD model while showing the recorded media format; broadening physical-media ownership semantics requires an explicit domain change.

Default sort: Title; offer Artist, Release year, Recently added, Rating. Persist user preferences locally. Search continues to find titles, other titles, credits, tracks, catalogue numbers, barcode, boxes, and locations. Add a result-context subtitle such as “Matched other title” where feasible; no need to rebuild the proven search index merely to restyle results.

Data loading: fetch artist/cover/availability summaries in bounded batched queries. Avoid per-card database queries, NAS existence checks, or synchronous image decoding. Cancel superseded search tasks and protect against out-of-order results.

Empty states distinguish an empty library (“Add your first album”) from no search/filter results (“Clear filters”). Offer useful actions directly.

### 12.7 Album page: reading layout

Use a ScrollView/composed page rather than a giant Form for reading.

Regular-width layout:

    Back to origin                               Edit Album   More

    [                     ]  Album title
    [     Front cover     ]  Primary artist
    [                     ]  Other titles, when recorded
    [                     ]  Edition · year · label · country · format
    Change cover…            Key credits, with roles
                             Owned / available / offline status
                             Physical location or box link
                             Play   Shuffle   Favourite

    Catalogue details: catalogue no. · barcode · remaster · rating
    Tracks                     Credits             Files & Notes
    Disc heading
    Number   Track / work and movement             Duration   More

This is a hierarchy guide, not a requirement to put all fields into fixed horizontal rows. Wrap/reflow gracefully. Catalogue details stay near identity, outside the track list; do not reintroduce a full-width label-at-left/value-at-far-right form.

Other titles:

- User-facing name is “Other titles”; keep album_alias as the internal entity.
- Display meaningful nonduplicate variants immediately below title/artist, with a compact language/type label when useful.
- Show up to two initially, then “Show all titles” expands in the same identity area.
- Edit title and variants in the same album editor, including add/edit/remove and optional locale/type.
- No empty Other titles section or Add Alias card at the page bottom.
- A variant is searchable and never creates or renames an album implicitly.

Credits:

- Show primary artist prominently; display relevant composer/conductor/ensemble roles below, in readable text.
- Limit the initial secondary summary to roughly three credits, with “View all credits” selecting the Credits section.
- Full credits group by role and link to contributor pages.
- In browse mode, no edit/remove buttons on every credit. Edit Album exposes credit editing.
- Editing a shared person's canonical name must explain that it affects other credits; an album-only credited-name override is a separate action.

Details and actions:

- One Change cover action next to the cover. Click the image to open the artwork viewer.
- Location and box names are navigable breadcrumbs. Display the inherited location for a boxed album.
- A physical album without audio shows “Physical copy · No digital audio attached” and Attach digital files. Hide unavailable Play/Shuffle.
- An offline digital album explains the unavailable folder and offers the relevant reconnect/issue route.
- A partially playable album shows a count and plays only resolvable tracks, with a clear summary of skipped tracks.
- Availability uses cached catalogue/root state; resolve and verify files again at actual playback time. Browsing must not probe every NAS file.
- More holds secondary commands, including Recently Deleted and advanced file operations. Do not place permanent deletion beside Play.

Tracks:

- Default columns: number, title, optional artist, duration, status, one More menu. Show the current-playing marker in the number area.
- Double-click/keyboard activation can play a playable track; a visible row action/menu provides an equivalent route.
- More: Play Next, Add to Queue (only once implemented), Add to Playlist, Lyrics, Track Details, Edit Track, Remove from Album.
- Disc/track creation and reordering belong in Edit Tracks/Organize mode. Preserve removal confirmations and existing reference/playlist cleanup semantics.
- Classical display supports work headings and movement titles without flattening or renumbering musical positions incorrectly.
- Catalogue tracks without assets remain readable and explicitly unplayable.

Files & Notes:

- Show physical/catalogue notes and source file information under clear subheadings.
- Expose existing metadata inspector, source format, root/path, and availability. Never claim unmeasured DAC output or bit depth.
- Place “Write catalogue changes to FLAC files…” in the Files area/advanced actions only when candidate FLAC assets exist. Do not read or prepare writes simply to decide menu visibility.
- Opening that action starts the existing preview; confirmation, backups, journal, verification, and undo remain mandatory.

### 12.8 Editing and artwork

Edit Album is one resizable editor with sections Identity, Edition, Credits, Physical Copy, Notes. Other titles belong to Identity. Use readable aligned fields and preserve unsaved input while moving between sections. Save commits the intended draft; Cancel discards unsaved changes. Confirm discard only when there are actual changes.

Normalize fully blank added credit rows away. A row with a role-specific override or other meaningful input but no name is incomplete and gets an inline error. Keep at least one meaningful contributor for physical entry under the current product rule. Explain missing requirements next to the relevant field and summarize them near Save.

Validate numeric fields explicitly: invalid nonempty years must not silently become nil. Keep a visible error after submission failure and preserve the draft for retry. Show progress during saves and prevent duplicate submission.

Artwork viewer:

- Selected cover appears large with optional front/back/booklet/disc thumbnails when records exist.
- Choose image, select front cover, and inspect source/provenance are deliberate actions.
- Reuse managed-artwork copying. Never delete the original chosen image.
- If select-existing-cover functionality is missing, implement a transaction that switches selection without duplicating files.
- Legacy “Make Portable” becomes “Store a copy with the library,” with its existing copy/rollback protections.
- Keep provenance/path/managed-state in Details. Never show a second oversized static cover at the bottom of the album page.
- Remote artwork failure offers retry, local image selection, or explicit Save without cover; no silently dropped cover promise.

### 12.9 Physical album entry and MusicBrainz

One workflow workspace, with Back/Continue and preserved draft state:

1. Find: search by title/artist, barcode, catalogue number, or paste a MusicBrainz release URL. Enter manually is visible from the start.
2. Review: select a specific pressing; inspect cover, artist, release date, country, label, catalogue number, barcode, format, discs, and track list.
3. Your copy: choose direct location, box set, or Set location later; optionally add a note, rating, and favourite.
4. Save: Add Album creates the confirmed catalogue draft and opens the resulting album.

Use at most one main sheet/window; candidate selection and review should not require a stack of modal sheets. The step labels may be combined on wide screens, but the state machine must remain explicit.

Review defaults:

- Import the selected release's provided fields and cover only after the user's selection; preserve user edits when returning from a different step.
- Changing to a different release shows which edited fields will change. Do not blend residual values from two releases silently.
- Provide an optional “Include track listing” control, enabled only when complete structured media/track detail is available.
- Keep remote lookup user-triggered. Retain the shared request timeout, caching, rate limit, and generation/cancellation protection.
- Clearly distinguish search results, loading selected release detail, no results, unavailable cover, offline service, and saving.

Implementation details:

- Current ExternalReleasePreview.trackTitles is flattened. Add a structured medium/track preview model before saving track lists: medium position/title/format, track position/display position/title/duration, optional credits/IDs where reliably supplied.
- Decode missing/irregular provider fields defensively; preserve catalogue numeric ordering separately from original display positions.
- Extend the atomic create use case to optionally create discs/tracks with credits and selected artwork. No digital assets are created; those tracks remain unplayable.
- Keep the old no-track manual-entry path valid. Provider failure must not prevent manual entry.
- Validate pasted URLs as MusicBrainz release identifiers using a fixed trusted API origin. Do not fetch arbitrary pasted URLs or interpret release-group links as exact pressings.
- Barcode search is typed/pasted text in this phase. Camera scanning and OCR are deferred.
- Preserve leading zeros in barcode/catalogue fields; encode provider queries safely.
- Duplicate suggestions prioritize exact external release ID when stored, then barcode/catalogue plus artist/title. Explain the evidence. Title alone must not block saving another pressing.
- Offer Open existing album or Add separate edition. Do not merge automatically or overwrite existing metadata.
- Persist external IDs/provenance only through an appropriate existing table/use case, or add a reviewed migration if needed; do not hide them in notes.
- Offer inline location creation with clear persistence semantics: either stage it until album Save, or explicitly label that Create Location saves it immediately and survives cancelling the album. Prefer staged creation if safely supported by the transaction.

### 12.10 Digital import and review

R4a implementation checkpoint (3 October 2026): physical entry now uses one resizable Find/Review/Your Copy workspace, retained lookup and draft state, visible manual fallback, inline year/credit requirements, blank-row normalization, guarded save progress, confirmed release replacement, explicit immediate-location semantics, and navigation to the saved album. Existing title/artist and cover services are reused; no schema/source-media changes. Automated validation is recorded in HANDOFF.md. Native visual/workflow acceptance is pending because the validation Mac was locked. R4b still owns barcode/catalogue/release-URL queries, external-ID provenance, duplicate suggestions and optional structured tracks; no claim of full R4 acceptance.

R4b lookup checkpoint (3 October 2026): Find now supports barcode, catalogue number with optional artist, and pasted exact MusicBrainz release URLs alongside title/artist/manual entry. Typed input/query/URL validation, distinct cache namespaces, fixed API origin, stale-response protection and concurrent rate-limit reservations are covered by offline tests. Disposable native checks verify lookup-mode layout and invalid-link recovery; the previously pending R4a manual save/open and Back/validation path also passed. Live provider results, failed-cover recovery, broader appearance/keyboard checks and full R4 acceptance remain pending. Next R4b slice: external-ID provenance and evidence-based duplicate suggestions, then optional structured track creation with atomic persistence.

R4b identifier/duplicate checkpoint (3 October 2026): physical-entry saves now atomically retain the selected MusicBrainz release reference, and Review offers explained exact-ID or barcode/catalogue-plus-identity suggestions with Open Existing / Add Separate Edition choices. Schema 17 preserves identifiers while changing uniqueness to include the owner, so a deliberate separate copy can share the release ID. This does not merge metadata or attach source assets. Acceptance and exact validation scope are in HANDOFF.md. Next: structured medium/track previews and optional atomic physical track creation; import-proposal ID association and the remaining live-provider/cover/UI acceptance are still pending.

R4b structured-track checkpoint (3 October 2026): Find and Review now show grouped medium titles/formats, numeric positions, original printed numbers and available durations. Review's Include track listing is off by default and requires complete, uniquely positioned media and tracks; pregaps at position zero are retained. Missing/ambiguous/truncated lists and unsupported data-track content cannot be silently imported. Included discs determine the album disc count and save atomically with identity, credits, placement, release reference and artwork in one revision, without digital assets. Manual/no-track entry remains valid. Track-specific artist credits/recording IDs are not imported in this slice; do not infer composer/performer roles from recording artist credits. Remaining R4 acceptance (including cover-failure recovery, release replacement and responsive/keyboard appearance) is tracked in HANDOFF.md and MAC_AND_NAS_TESTING.md before moving to the R5 import review workspace.

R5a workspace checkpoint (3 October 2026): selected-candidate review replaces the long proposal cards, with wide list/detail and compact picker/detail layouts. Categories map existing states; Add/Skip advance to a pending candidate, Return to Review restores skipped items, and Open Album/Back retain the batch origin. Category/selection are device-local. Source tags/paths and scan diagnostics are expandable; saves and metadata reads block duplicate actions. Automated temporary-fixture tests cover selection, categories, explicit actions and idempotent retry. Native layout acceptance remains blocked by a reproducible UI automation-helper crash. MusicBrainz comparison and attachment retain their existing dialogs; integrating those into the selected review area and adding album-origin attachment are the next R5 slices. R4 acceptance remains pending rather than implicitly complete.

Entry: Add Album → Import Music Folder, or Imports → Scan Folder.

R5b field-review checkpoint (4 October 2026): a selected MusicBrainz release now exposes its field comparison inside the selected import candidate instead of a second modal. Every field begins unchecked; explicit Apply updates only the proposal and remains separate from Add. Inline errors retain choices for retry, successful Apply clears them, and replacing the selected release resets them. Track comparison is expandable; count mismatch disables track-title application. Existing lookup and attachment dialogs remain for subsequent R5 slices, as does album-origin attachment. The user reported R5a works; that is manual acceptance, not completion of every visual/provider check. Exact automated validation and delivery are recorded in HANDOFF.md.

Flow:

1. Choose an existing registered folder or authorize a new folder. Reuse compatible existing registration rather than creating duplicate roots.
2. Scan and read metadata under one visible progress experience, with Cancel and clear completion/error counts.
3. Review album candidates, grouped into Needs Review, Ready, Added, and Skipped presentation categories mapped to existing persisted states.
4. For each candidate, choose Add new album, Link to existing album, or Skip.
5. On success, offer Open album and continue with the next pending candidate.

Import workspace: compact candidate list at left, selected album review at right on wide screens; single-page navigation at narrow widths. Show cover/title/artist and a concise pressing summary. Raw tags, paths, scan logs, and batch IDs belong in Details.

R5b lookup checkpoint (4 October 2026): Find on MusicBrainz expands within the selected candidate. Import and physical entry share the four-mode lookup and release-detail component; import uses a compact result picker and Choose for Comparison. Choosing retains full release metadata but never applies fields or adds an album. Failed selection remains open for retry; closing lookup or changing candidates cancels search, and selection blocks overlapping workspace mutations. Explicit cover JPEG export remains separate from managed-cover approval. File attachment remains a dialog; inline pairing and album-origin attachment are next.

MusicBrainz matching belongs within the selected candidate review workspace. Use a shared candidate/detail component with physical entry, but preserve different save semantics: physical entry creates a new draft; digital review applies explicitly selected proposal fields before final import.

Attachment:

R5 album-origin checkpoint (4 October 2026): Album Detail exposes Attach Digital Files without entering Organize. Its workspace fixes the target, selects existing batch/pending candidate data, or explicitly opens the shared registered-folder scanner. New scan completion never silently reads metadata or attaches: Read Metadata and pairing acknowledgment remain deliberate actions. Scanner startup is repeat-click guarded. Close preserves scans/proposals; successful Attach refreshes the originating album. Mismatch review or separate-album creation explicitly navigates to Imports. Functional R5 entry/review/attachment components are now present; native/provider/appearance acceptance remains outstanding before declaring R5 complete.

R5b attachment checkpoint (4 October 2026): Link to Existing Album expands target search/selection and every file-to-track pair inside Import Review. Acknowledgment is required before explicit Attach; changing target, proposal or catalogue revision invalidates the preview and acknowledgment. Preview responses are cancellation/token guarded. Compatibility failures remain explained, with Review Matching or Return to Add a Separate Album, never Force Attach. Success shows Linked/Open Album and advances to a pending candidate. Target selection uses the full active catalogue rather than current browse filters. Existing transaction/retry/source-safety services are unchanged. Album-origin attachment remains the next slice; native visual acceptance is pending.

- From an existing album, Attach digital files opens this workflow with that album as the intended target.
- Still show file-to-track pairing and existing compatibility failures.
- Revalidate compatibility and root-relative path uniqueness transactionally.
- Preserve existing catalogue titles, credits, and artwork unless the user separately approves specific corrections.
- A mismatch offers Review matching or Add separate edition, not an unsafe Force attach.

Resume: persisted candidates survive closing/reopening; selection/filter restoration is device-local. Keep retry idempotent. If batch actions are added, report per-album results and allow retry of failures; never claim the whole selection succeeded after partial failure.

Do not perform online searches for every scanned album automatically. “Ready” means ready for explicit review/save, not authority for unattended import.

### 12.11 Player, queue, and lyrics

R6 timed-lyrics checkpoint (7 October 2026): supported saved LRC shows line-level highlighting, optional Follow Playback scrolling and an Original LRC view. Parsing is cached per accepted track/revision read, never on progress ticks. The lyric clock is track-relative for CUE (source time minus selected segment start), clears during loading/Stop or outside CUE bounds, and follows pause/backward/forward seek without its own timer. Conservative all-or-raw parsing supports basic minute/second timestamps, 1–3 fractional digits, repeated stamps, same-time translations, metadata and signed millisecond offsets; unsupported/malformed/mixed documents retain complete raw text instead of dropping lines. Blank cues clear previous words. No word-level timing, click-to-seek command, provider, catalogue write or engine change is added. Native follow/resize/selection and real-audio CUE/DSF acceptance remain pending.

R6 manual-editor checkpoint (5 October 2026): shared Album/Now Playing editor loads a saved version for in-place editing, preserving its UUID/provenance and captured track, and marks manual corrections user-edited. New Lyrics intentionally starts another version; Save retains its draft UUID across failure/retry, including a post-commit refresh failure. Busy guards prevent duplicate submissions and switching/dismissal during writes. Read failures offer Retry separately from empty state; save/delete failures retain drafts and remain visible. Switching/closing dirty drafts requires discard confirmation; saved-version deletion requires confirmation. Database writes reject cross-track UUIDs and missing/deleted targets. Source media remains unchanged. Native confirmation/modal/keyboard/appearance acceptance is pending; timed LRC highlighting is next.

R6 saved-lyrics checkpoint (5 October 2026): Now Playing includes a track-keyed Lyrics panel below Queue, with plain text, preserved raw LRC timestamps, a language/version picker, neutral empty/instrumental states, Retry and Add/Manage Lyrics through the existing Mac editor. Reads are catalogue-only and reject stale track/revision/cancelled responses. Editor targets remain captured when playback changes; saves refresh via the existing catalogue revision. Timed highlighting/autoscroll is not implemented in this slice and is explicitly labeled. No provider, automatic save, tag write or audio-engine change is added. Native modal/keyboard/appearance acceptance remains pending.

R6 expanded-player checkpoint (5 October 2026): a directly accessible Open Now Playing control presents large artwork, full track/artist/album identity, shared transport/progress/secondary controls and the same actionable Queue content inline. Wide layouts place Queue beside the playback card; compact layouts stack it in a scrolling panel with Close/Escape outside the scroll area. Open Album closes the panel and keeps origin navigation; Audio Details uses the existing inspector in a nested presentation. Opening/closing never starts or stops playback. Lyrics remain the next slice, with no placeholder command or internet provider added. Native layout, modal/error, keyboard and audio acceptance is pending.

R6 queue-selection checkpoint (4 October 2026): Queue rows explicitly play the chosen position from its beginning via the existing preparation/generation pipeline, without replacing order or repeat/shuffle preferences. Rows stay selectable during loading; unresolved entries and cache maintenance disable selection. Index plus expected track identity rejects stale row actions. Duplicate-safe restoration retains repeated positions without autoplay. Isolated controller regressions use a named disposable preferences suite, disabled system integration/preloading and controlled preparation callbacks. Queue editing/Play Next, expanded player and lyrics remain later work; native audio/CUE/DSF acceptance is pending.

R6 identity checkpoint (4 October 2026): the player now resolves queued track-to-album identities in chunked catalogue-only reads, then reuses cached album-artist and selected-cover summaries. Identity follows currentTrackID rather than browse selection; queue/revision requests and cover reads reject stale/cancelled results. Cover/title opens Album Detail without playback changes and Back retains the origin, including Playlists and Locations. Missing/deleted identities or read failures retain a non-navigable placeholder. Native artwork/navigation acceptance remains pending; queue selection, editing, expanded player and lyrics remain subsequent work.

R6 first checkpoint (4 October 2026): the mini-player uses a fitting single-row layout at wide widths and a two-row layout with full-width progress at compact widths. Volume, shuffle, repeat, Stop and Audio Details move into Playback Options in compact mode. Queue stays directly accessible in both layouts and displays actual order, current index and unavailable entries from already-resolved playback data, without filesystem access or autoplay. Queue is read-only in this slice; selection, editing, current-track album/artwork identity, expanded player and lyrics remain subsequent work. Native compact/wide, keyboard and appearance acceptance is pending.

Compact player has cover/title/artist at left, transport/progress centrally, volume and Queue at right. Click identity to open its album or expanded player. At compact widths, move volume and secondary repeat/shuffle controls into an accessible popover. Stop may be secondary; Pause stays prominent.

Expanded player provides large cover, title/artist/album, transport, queue, lyrics, and Audio Details. It is presentation around the existing PlaybackController, not a new audio engine.

Queue:

- Display actual playback order and current index.
- Selecting an entry uses the existing resolved playback pipeline.
- Implement Play Next/Add to Queue/reorder only with explicit queue semantics and meaningful queue tests; do not draw enabled commands without behavior.
- Preserve repeat/shuffle selection, restored queue, no autoplay on relaunch, and latest-selection-wins behavior.
- Resolve artwork/artist through a batched/cacheable catalogue summary keyed by current track ID, not stale view selection.

Loading retains existing DSF percentage/estimate and NAS opening feedback. Show “Preparing playback” as the main message, with conversion/audio details available when useful. An older cancelled request must not replace the newest title, cover, progress, or error.

Lyrics use existing manual/plain/LRC storage. Empty state offers Add lyrics on Mac; instrumental works do not produce a warning. No internet lyrics provider is part of this redesign.

### 12.12 Contributors, locations, box sets, and playlists

Artists & Contributors:

R7 contributor checkpoint (7 October 2026): role-filtered, name/sort-name-searchable browsing shows initials, readable roles and unique active album counts. Detail groups identity/sort name/roles/count with role-filtered cover rows, including album and track credits. One batched active-credit read per catalogue reload replaces detail-specific asynchronous album reads; duplicate role edges and repeated tracks never multiply albums. Summaries use the full active catalogue independently of album search. Shared identity edits retain the existing scope explanation and do not merge same-name people. Browser filters and detail role stay in shell state for Back navigation; removed role choices clear after refresh. No portraits/provider, SQL in views, source media or schema changes. Native keyboard/resize/Back and live shared-edit acceptance remain pending; next R7 slice is hierarchical location browsing.

- Searchable names with role filters; use initials/placeholders where no portraits exist rather than adding an unsolicited image service.
- Detail shows name, roles, album count, and credited album covers.
- Role-filtered album navigation supports classical collections.
- Shared-name edits explain their scope; do not merge people on fuzzy name similarity.

Locations:

- Tree or breadcrumb navigation, full hierarchical names, album/box counts, and covers in the selected location.
- Move a selection through a labelled Move action and location picker; drag-and-drop can be an enhancement.
- Preserve cycle prevention, inherited box location, and deletion guards.
- Direct albums and albums inside a box must be distinguishable to avoid double-counting.

Box sets:

R7 box-set checkpoint (7 October 2026): searchable title/edition/location cards show counts and existing member artwork or a box placeholder. Detail groups title/edition/inherited location/count with ordered cover rows. Explicit Organize mode exposes earlier/later and Remove from Box; it stays retained across album Back. Removal retains the placement decision, not album deletion. Adjacent movement validates the displayed active order atomically and resolves actual stored order across deleted-member gaps. Full-catalogue Add/Move search excludes current members, keeps cross-box confirmation and does not inherit global album search. Busy guards cover reorder/add/remove; stale reorder shows refresh/error recovery. Dragging, editing box identity/location and broad accessibility/appearance acceptance are not claimed. Next: playlist browsing/detail and in-place track organization.

- Header with title, edition, inherited location, member count, and optional available artwork.
- Members are ordered cover rows/cards that open album pages.
- Organize mode supports reorder and remove; retain keyboard-accessible movement commands alongside dragging.
- Removing a member opens the existing placement decision and never deletes its album.

Playlists:

R7 playlist row-action checkpoint (23 October 2026): listening rows expose one fixed-width secondary menu with Play from Here, Show Album, Organize Tracks and confirmed Remove from Playlist. Show Album uses full active metadata and the retained playlist-origin route, not global album search; Back preserves playlist context. Missing album metadata disables its action. Organize retains visible Earlier/Later/Remove and drag handles rather than a duplicate menu; no queue, persistence or media semantics change. The inconclusive native drag check from 0.50 remains pending, not implicitly accepted by continuing this independent slice. Next: R8 Settings category/action audit, then the first incomplete wording or recovery-flow slice; retain all destructive guards and explicit outstanding R7 acceptance.

R7 playlist drag checkpoint (13 October 2026): Organize exposes handles, before-row insertion feedback and a move-to-end drop area; listening mode hides drag handles/end target and keeps Earlier/Later as an accessible fallback. A drag carries its starting UUID order, and both UI and persistence reject stale commands. Before-target/end moves validate active playlist, complete order and membership transactionally, preserve duplicate-entry identity, normalize gaps and journal one revision; self/unchanged drops are no-ops. Multiple/external-format/cross-playlist drops do not add or move media. Native drag/scroll/cancel and accessibility acceptance remains evidence-specific. Next: consolidate playlist row secondary actions in listening mode, keeping organize controls and entry-only removal safeguards.

R7 playlist Shuffle checkpoint (10 October 2026): header Shuffle randomizes all resolved occurrences before playback preparation, not just the tracks after a fixed first song. Saved catalogue order is untouched. Shared controller toggle now uses queue-position identity, preserving duplicate track occurrences; unshuffle restores the original resolved sequence and same occurrence without another load. Empty playlists disable Shuffle; all-unplayable resolution reports the existing error without replacing the queue. Normal Play resets shuffle, repeat remains unchanged, and queue editing/Play Next remain deferred. Next: playlist organize-mode drag reorder, retaining keyboard Earlier/Later controls and atomic stale-order guards.

R7 multi-selection checkpoint (10 October 2026): Add Tracks now offers checkboxes, Select Matching, Clear Selection and selected/hidden-count feedback while search retains choices. Selected tracks append in catalogue order, not click order. A stable captured batch survives retry; persistence validates all identities/active targets and inserts/journals atomically with no partial success. Fully saved retry is revision-free; partial saved requests refuse further insertion for user review. Duplicate tracks already in a playlist remain allowed, with new entry IDs. Busy dismissal and post-failure selection locks remain. Next: playlist Shuffle using the existing playback path, without queue editing or source-media changes.

R7 playlist artwork/header checkpoint (10 October 2026): browser/detail reuse existing selected fronts in deterministic playlist order, capped at four distinct albums. Duplicate entries do not multiply tiles; missing metadata/covers use a placeholder. One/two/three/four-cover layouts share the existing artwork renderer, without fetching or changing covers. Detail separates title/count/recorded totals from a responsive Play/Add/Organize strip; empty-browser guidance now describes in-place adding. Multi-cover native rendering, resizing, VoiceOver and light/dark remain acceptance checks, not inferred from selection tests. Next: multi-selection in Add Tracks with explicit selected-count feedback and atomic/idempotent persistence; Shuffle and queue editing remain deferred.

R7 playlist status/duration checkpoint (10 October 2026): playlist and Add Tracks rows show recorded audio status (available, offline, permission required, unavailable or no digital copy). Status uses the same first asset by ID as playback resolution, with root state taking precedence; it never probes files or repairs references while rendering. Header shows recorded available-entry counts. Browser/detail duration totals count duplicate entries, omit empty totals, distinguish unrecorded/partial durations and guard overflow. Labels explicitly say catalogue/known duration. Cover collage and further visual polish remain next; playback/controller behavior is unchanged.

R7 playlist safety checkpoint (8 October 2026): resolved playback carries entry UUIDs until selecting the start index, so the second duplicate row no longer selects the first track occurrence. Missing/unplayable selected entries fail explicitly rather than falling back to another duplicate. Earlier/Later now targets displayed neighbors by entry UUID and validates expected order plus adjacency atomically; deletion-created position gaps are normalized on successful movement. Stale/nonadjacent/wrong-playlist commands leave revision/order unchanged and expose Refresh Contents. UI numbering and end controls follow displayed order. Existing audio preparation/controller and unavailable-entry skipping remain unchanged; native audio acceptance is still required.

R7 in-place track checkpoint (8 October 2026): detail now shows album title, explicitly labelled album artist and known duration. Add Tracks opens a searchable single-selection sheet over the current playlist, covering track/album/album-artist metadata from the full active catalogue. Duplicate entries remain permitted. A stable entry UUID makes retry idempotent after a committed write followed by refresh failure; the attempted selection is locked until retry or dismissal. Adds revalidate active playlist and album/track inside the transaction. Cover collage, track-specific artist/availability, total duration, multi-selection and Shuffle remain subsequent work. Existing duplicate-entry playback-start and ordering-gap audits remain open.

R7 playlist foundation checkpoint (8 October 2026): name search, counts and no-match recovery now follow the organization browser pattern. Counts/detail share one batched active-playlist contents snapshot, preserve duplicate-entry identities and are independent of global Albums search. Empty detail keeps identity/count/controls visible. Explicit Organize mode reveals existing movement/removal controls; removal confirms entry-only scope and busy guards block repeat mutations. Playback/queue resolution is unchanged. This is not the complete playlist design: cover collage, track artist/album/duration/availability summaries, in-place Add Tracks and richer organization remain next.

- Header uses a collage of existing album covers, count, duration when known, Play and Shuffle.
- Add Tracks opens a searchable picker inside the playlist workflow; selected tracks are added without navigating away.
- Rows show track, artist, album, duration and availability, with one secondary menu.
- Reorder by drag and keyboard commands; removal is clearly “Remove from playlist.”
- Empty state includes Add Tracks. Any duration total based on incomplete data must be labelled accordingly.

### 12.13 Settings, issues, onboarding, and recovery

Settings has functional selection routing:

R8 existing-folder permission renewal (6 November 2026): Renew Access selects the registered folder and replaces its bookmark in place. Selection must match the standardized stored path; a known stored volume UUID must match the selected volume. The database write checks the expected stored path atomically, preserves root ID/name/scope/volume and all relative references, and rejects stale/removed roots or empty bookmarks. No relocation, duplicate root creation, scan or asset relink occurs. Next: disposable authorized-folder renewal acceptance and explicit moved-folder recovery design; do not relax identity checks to imply relocation support.

R8 Music Folders scan controls (6 November 2026): per-folder controls distinguish Scan Folder from Rescan Folder, show current scan progress/latest outcome and provide Review Scan even when the folder is offline. Newly admitted scans route to their Imports batch. Startup, access-check and scope errors stay next to the folder; duplicate starts are blocked while startup/access checking or any known scan on that root is active. Check Access is now visible rather than only in the context menu. Service/global scan coordination and explicit permission renewal remain separate. Next: existing-root permission renewal workflow audit, preserving root identity and references.

R8 scan chooser feedback (6 November 2026): extracted ScanRootPicker explains whole-folder versus album-subfolder scans, registration/access requirements and review before adding releases. Startup/file-selection errors remain selectable inside the sheet; duplicate submission and dismissal stay blocked during startup. Albums routes a newly admitted batch into Imports; album attachment retains its own callback. Debug registered-folder acceptance supplies a stale temporary root without a bookmark, exercising permission refusal without a scan/media read. Next: Music Folders first-scan labels, progress and review routing; successful real permission/scan acceptance remains separate.

R8 first-run guidance (6 November 2026): the unfiltered empty album library now presents physical-collection and digital-music starting cards with purpose and safety explanations. Import Music Folder opens Music Folders setup when no root exists, or the registered-folder scan picker otherwise. Empty Music Folders explains permission, registration and scan/review steps. Search/filter no-results retain their clear action. Debug empty-library composition supports isolated native checks; it does not register folders or scan automatically. Next: registered-folder first-import progression and task-local permission/scan feedback audit.

R8 partial rollback checkpoint (6 November 2026): temporary-fixture coverage now stops recovery after the original database has returned and after archive artwork has returned, before reopen. Both restore types retain valid originals/recovery references, refuse edits/retry and keep review-required guidance rather than claiming success. No production behavior change was needed. Next: return to the R8 first-run empty-library workflow audit; crash/restart recovery and full accessibility/device acceptance remain separate open scope.

R8 original-move recovery (6 November 2026): temporary regressions exposed false incomplete recovery when a database/artwork move failed before all originals reached rollback storage. Restore now tracks completed moves, preserves originals still in place and reopens the prior catalogue before reporting recovery. Both archive move boundaries and database-only move failure are covered with retry. Database-only restore refuses a missing/unresolved database; unique recovery filenames preserve consecutive prior catalogues. Next: audit rollback failures after some originals have already been restored; process restart remains separate acceptance.

R8 partial artwork-copy checkpoint (6 November 2026): temporary-fixture coverage interrupts archive installation after the database copy and a partial first artwork file. It checks recovery of the original live artwork set, writable catalogue/retry, and retained originals plus blocked edits when rollback fails. This uses the existing flat artwork archive contract. Next: original-file move failure acceptance; crash/restart and unrelated scan/edit coordination remain separate gaps.

R8 partial-copy checkpoint (6 November 2026): temporary-fixture tests now cover a truncated database replacement in both restore types, with successful rollback/retry and deliberately failed rollback/retained recovery. The fault is internal, one-shot and confined to validated temporary paths. This does not cover partial artwork copying, failure while moving originals or process termination/restart. Next: bounded archive artwork-copy interruption coverage using the same temporary-only safeguards.

R8 cross-category recovery context (6 November 2026): Sharing and Advanced now show the retained Recovery Needs Review guidance and explain unavailable actions. Backup & Restore retains its existing guidance location. Advanced suppresses a maintenance status that exactly duplicates the review message; different status details remain. Navigation/category shortcuts stay available. This presentation change does not clear recovery state or enable a repair/retry action. Next: R8 acceptance-gap audit and a bounded next slice, retaining explicit device/VoiceOver/partial-copy limitations.

R8 recovery-message native checkpoint (6 November 2026): Debug navigation can supply synthetic recovered/incomplete outcomes through existing local feedback without executing restore/file operations. Native compact light inspection confirmed recovered wording/retry explanation and blocked incomplete-recovery controls, but found duplicate long guidance. The matching local archive error is now suppressed when the retained review message already shows it; different errors remain visible. Corrected light/dark evidence and limitations are recorded in HANDOFF. Next: recovery context on other affected Settings categories and remaining accessibility acceptance.

R8 recovery outcome messages (5 November 2026): restore failures now distinguish reopened previous catalogue from incomplete automatic recovery. Messages retain original/rollback details and point to recovery data when incomplete. Rollback removals/moves and sidecar cleanup are checked before success wording; the recovered catalogue reloads before reporting success. Incomplete recovery leaves the database unavailable and blocks Settings sharing/backup/restore/maintenance actions for that session, with readable recovery guidance. Preflight errors retain their original meaning. Next: native recovery-message presentation with synthetic outcomes; crash recovery and partial-copy failure remain separate acceptance.

R8 forced installation rollback checkpoint (5 November 2026): temporary recovery composition can inject a one-shot error after replacement files are copied, before migration/open. Complete archive and database-only restore tests verify rollback to the live title/revision, current artwork, idle queue, subsequent catalogue edit and successful retry. Archive test also verifies retained complete recovery and cleanup of rollback staging. Tests exposed a retained old database connection causing disk I/O failure during archive rollback; restore no longer captures that connection across file replacement. Normal startup cannot enable fault injection. Partial copy, rollback I/O failure and process termination remain separate boundaries. Next: recovery status/error UX audit against the validated failure paths.

R8 reset/database-restore acceptance checkpoint (5 November 2026): temporary integration tests exercise public LibraryStore reset and database-only restore paths. Checks cover exact confirmation refusal without recovery creation, preserved registered roots/source sentinel, verified complete pre-reset archive, empty post-reset catalogue/artwork store, restored database title, retained pre-restore database, unchanged current artwork/audio and tampered-backup refusal before replacement with queue reuse. A regression exposed verification changing backup bytes; verification now uses a read-only integrity/schema check, with migration deferred to the installed copy. Repeated verification preserves the checksum payload. This is local automated acceptance, not live/NAS or forced installation-failure rollback. Next: isolated forced installation-failure rollback coverage.

R8 dark presentation checkpoint (5 November 2026): a Debug navigation appearance override supports repeatable dark checks without changing the Mac theme. Compact native screenshots/AX inspected General cards, recovery activity, Library Health and unconfigured Sharing. Text/icon running/waiting cues, album-specific health action labels and disclosure expanded state remained available; no obvious overlap/unreadable text was found in these views. This is visual/AX evidence, not measured contrast or spoken VoiceOver acceptance. Next: isolated reset/root-preservation and database-only restore acceptance, keeping full keyboard/VoiceOver checks explicitly pending.

R8 direct Settings keyboard navigation (5 November 2026): the app now exposes Settings… with Command-comma and a Settings Categories menu with Command-Option-1 through 7 in displayed category order. Commands route through the focused window's shell and can leave album detail to reach Settings; Command-comma retains the selected category, explicit category commands select it. They perform navigation only. Full Tab/disclosure and VoiceOver acceptance remain separate from these direct routes.

R8 compact/keyboard checkpoint (5 November 2026): Debug navigation supports `--compact-settings-fixture` to constrain content to 980 × 640, avoiding unreliable native resize gestures. At that size, recovery header/activity labels remained readable and expanded database-only controls were reachable by scrolling. Category menu selection with arrow keys/Return passed after pointer opening. Tab reached the content list, but full keyboard-only focus traversal and disclosure activation were not established; no system keyboard preferences were changed. Next: focused keyboard traversal/accessibility audit, retaining partial acceptance rather than claiming all keyboard checks pass.

R8 native activity walkthrough (5 November 2026): Debug-only navigation controls hold three synthetic queue operations and release them one at a time without file operations. Native checks verified sharing running with two waiting requests, category retention into Backup & Restore and Advanced, progression to archive restore then database backup, and activity removal at idle. General remained revision 499/241 issues. Standard-width light appearance and AX labels were inspected; compact/dark/keyboard-only/VoiceOver remain pending. This is a validation checkpoint; user-facing Release remains 0.59. Next: compact-width and keyboard activity-panel acceptance, addressing observed layout issues only.

R8 isolated recovery integration (5 November 2026): internal fixture composition supports real archive export/restore and explicit snapshot publication entirely within a temporary child directory. Tests queue restore behind a suspended writer and publication behind restore, verify restored catalogue/artwork plus a verified pre-restore recovery archive, reject tampered input and check queue reuse. Fixtures disable persistent sharing configuration and background destination resolution; ordinary fixtures without a recovery directory refuse Application Support fallback. This is local service integration, not NAS/endurance or native acceptance. Next: native activity-panel walkthrough using a synthetic suspended queue, then remaining compact/accessibility acceptance.

R8 queue activity checkpoint (5 November 2026): Settings Sharing, Backup & Restore and Advanced now show the active service operation and waiting requests in FIFO order, including automatic work. Per-action spinners describe submitted requests rather than claiming queued work is executing. Activity clears after completion/failure/cancelled waiters; labels contain no destination paths or media details. Next: isolated configured recovery/transfer integration fixture and native activity-panel acceptance.

R8 recovery exclusion checkpoint (5 November 2026): archive export/restore, database restore, reset and safe cleanup join the sharing/backup queue. Recovery waits for existing writers and later transfers wait for verification, recovery creation, replacement/rollback and reload to finish. RESET confirmation remains mandatory. Scope does not cover arbitrary concurrent catalogue edits/scans. Next: expose queue waiting/running state clearly in Settings and validate recovery versus transfer ordering in an isolated configured integration fixture.

R8 sharing/backup service queue (30 October 2026): publication and database backup now share a FIFO service queue across manual, automatic, daily and termination-flush callers. Explicit-destination publication uses the same queue. Destination changes wait until tasks finish (action refuses while busy). Cancelled waiting requests do not run; prior writers are preserved and failures do not block later retries. This does not establish global recovery/mutation exclusion. Next: audit archive restore/reset versus background transfers using disposable data before expanding the guard.

R8 archive feedback (30 October 2026): complete archive export and restore now have separate session-local progress, success and selectable errors. Retry reopens the chooser; restore always requires fresh confirmation. Cancelling selection leaves prior feedback unchanged. Both actions participate in the manual Settings submission guard. Archive services, verification and recovery remain unchanged. Next: isolated background/manual service coordination audit and regression coverage; broader native recovery acceptance remains pending.

R8 explicit transfer feedback (30 October 2026): Sharing and database-only backup now show local progress, success and failure beside their controls, with deliberate retry after failure. A session-only coordinator synchronously blocks duplicate/cross-category manual submissions, retains separate feedback for each action, and does not depend on the category remaining visible. Destination changes and recovery/maintenance entry controls disable during these explicit transfers; existing maintenance blocks new manual transfers. Publication, backup verification, retention and background scheduling services are unchanged. This is a UI submission guard, not global serialization of automatic publication, daily backup or every catalogue mutation. Next: complete-archive failure/retry feedback and isolated recovery acceptance; background/manual service coordination remains a separate concern.

R8 health navigation checkpoint (29 October 2026): General's Library Health card now opens a dedicated, non-destructive Settings category with the recorded issue count, repair-priority groups, readable findings and album links. A Music Folders action reaches existing access/recheck controls. Viewing Health does not scan or change files, and empty state does not promise live connectivity. Settings' retained workspace preserves recovery/busy state while Health is visible; album Back retains the category/issue-list context. General/Playback summaries and JSON/CSV descriptions now match implemented features instead of promising absent preferences. Existing Advanced diagnostic groups remain; this does not consolidate all duplicate/import/relink workflows or establish full R8 acceptance. Next: task-local progress/error handling for sharing and database-only backup, retaining service and recovery guards.

R8 source audit (29 October 2026): all six categories route, but this is not full R8 acceptance. General has catalogue/folder/health summaries and JSON/CSV exports, not the display preferences implied by its summary; the health card's Review below wording does not lead to the Advanced issue list. Playback exposes DSF cache controls, not broader playback preferences. Music Folders has toolbar Add, scope, rescan, rename and access checks; explicit reconnect/permissions acceptance remains open. Sharing and recovery services exist, while presentation needs clearer purpose and task-local feedback. Advanced contains cleanup/reset, Recently Deleted, issue groups, relinking and history; destructive/device acceptance remains separate. Prioritize recovery meaning first, then General health routing and accurate category/export descriptions.

R8 recovery/sharing checkpoint (29 October 2026): complete catalogue archive is now the primary recovery option, including managed artwork but not source audio. Database-only backup is an advanced disclosure, with explicit exclusions and its existing dependency on the sharing folder. Task-local archive success feedback is visible beside recovery controls, without unrelated cleanup/reset status. Sharing uses Update Shared Library and distinguishes its read-only catalogue from a recovery backup, with technical revision details collapsed. Services, destination format, validation, checksums, recovery archives and reset protections are unchanged. No personal-data restore/reset acceptance is implied. Next: General health card navigation to issues and accurate category/export descriptions; busy/error coordination and broad recovery acceptance remain subsequent work.

| Category | Content |
|---|---|
| General | Appearance/display preferences and catalogue export |
| Playback | DSF cache usage/limit/clear and supported player preferences |
| Music Folders | Named roots, access status, authorize/reconnect, scope, scan |
| iPad Sharing | Publication destination, last successful update, update/retry, advanced revision details |
| Backup & Restore | Complete archive as the primary recovery route; existing database-only backup clearly distinguished |
| Advanced | Safe cleanup, diagnostics, history, Recently Deleted, guarded reset |

Use ordinary descriptions such as “Update shared library” with an explanation that the catalogue is shared and source audio is not copied. Preserve the distinction between publication snapshots, complete recovery archives, database-only backups, and audio files.

Library Issues is an actionable page linked from badges/errors: group unavailable folders, missing files, potential duplicates, and artwork suggestions. Each issue explains the affected music and offers the existing appropriate repair workflow. No automatic relinking or deletion.

First-run empty library offers Add physical album and Import music folder. Explain folder permissions at the point of selection. Sharing and NAS configuration are optional until needed.

Errors stay near the task, preserve input, and provide Retry/Choose another folder/etc. Reserve blocking alerts for operations requiring immediate acknowledgement. Success should identify what was added and provide navigation, not just dismiss a sheet.

Reset and destructive recovery keep current verified archive and exact typed confirmation requirements. Improving wording or placement must not weaken the service layer.

### 12.14 iPad follow-on

After the Mac milestones stabilize, apply the same album identity and browsing hierarchy to the companion while preserving read-only catalogue access.

- Setup chooses a shared catalogue source and named audio-folder mappings.
- On later launches, show the cached library promptly, with unobtrusive refresh status.
- Albums offers an artwork grid and a compact list. Automatic layout uses the grid at regular width and the list at compact width or accessibility text sizes. The companion remembers the layout on the device.
- Root mapping UI selects published named roots instead of requiring a user to type UUIDs.
- Move snapshot paths, revision numbers, root IDs, and local statistics into Settings/Details.
- Keep local favourites, recent play, queue/preferences distinct from Mac catalogue data.
- Audit snapshot payload availability before promising artist/cover parity. Add backward-compatible fields/capability handling and verified managed-artwork distribution if necessary; never expose Mac absolute paths or bookmarks.
- Publish bounded thumbnails for selected managed front covers, verify and cache them with the catalogue, then render covers from the offline cache. Follow the [companion thumbnail protocol and acceptance checks](IMPLEMENTATION_SPEC.md#companion-cover-thumbnails).
- Verified offline covers are visible in Albums and album details. The companion shows a placeholder when a cover is unavailable.
- Keep a compact playback bar visible across Albums and album details while a track is playing, paused, or opening. Reuse the same player for both screens and leave room below the last scrollable row. Save the usable playhead locally on pause.
- Show the playing album and edition below the track. Let listeners open that edition directly, including when the current search or filter hides it. Opening album details leaves playback running.
- Show the playing edition’s cover from the verified offline cache. Keep the music-note placeholder when its artwork is unavailable.
- Show elapsed time and duration in the playback bar, including when a track is paused or resumed from a saved position.
- Let listeners scrub the active track. Preview the target time while dragging, apply the seek on release, and keep the current pause or play state.
- Offer Previous and Next in the playback bar. Follow the published track order within the playing disc and skip tracks without mapped audio.
- After a track finishes successfully, play the next mapped track on the same disc from its beginning. Stop at the disc boundary.
- Offer Play Disc in album detail. Begin at the selected disc’s first mapped track, with the button disabled when the disc has no mapped audio.
- Mark the active track in album detail with a highlighted row and a Playing or Paused label.
- Provide a Jump to Active Track action in album detail so listeners can find the current row in long track lists.
- Open the playing album at its active track when the listener uses the playback bar shortcut. Album grid and list entries open at the top.
- Show the published disc number alongside the album title in the playback bar for multidisc editions.
- Offer Stop in the playback bar. Save the active position locally before releasing the player.
- Give the playback title and transport controls separate rows at compact widths and accessibility text sizes. Keep the playback timeline full width.
- Label an inactive track’s play action Resume when the device has a saved position for it.
- Offer Start Over in the options for a track with a saved position. Clear the saved position after playback starts successfully from the beginning.
- Show the saved time below Resume for inactive tracks with a local position.
- Publish the current track, album and position to the iPad Now Playing display. Route system Play and Pause through the shared player.
- When the iPad audio session is interrupted, pause and save the current position. Resume when the listener chooses Play.
- Pause and save the position when an iPad audio output disconnects.
- Accept seek requests from iPad Now Playing and save the selected position locally.
- Offer Previous and Next in iPad Now Playing using the same mapped tracks and disc boundaries as in-app playback.
- Handle Stop from iPad system media controls by saving the playhead and clearing playback.
- Support a single system Play/Pause action that saves the position when pausing and resumes the same track.
- Show the current album’s verified cached cover in iPad Now Playing when available.
- Show the published album artist in iPad Now Playing when a credit is available.
- iPad visual/device verification is a separate milestone. Do not mark it complete based on a Mac build.

### 12.15 Implementation architecture and change boundaries

The Mac UI currently lives mostly in MusicLibraryMacApp.swift. Avoid another large nested ViewBuilder change. Extract code incrementally around the feature being changed, keeping the composition root small and builds passing.

Suggested files/modules (names may be adjusted to existing conventions):

| Area | Suggested units |
|---|---|
| Navigation | LibraryNavigationState, LibrarySidebar, LibraryWorkspace |
| Design primitives | LibrarySpacing, ArtworkView, AvailabilityLabel, EmptyStateView |
| Albums | AlbumBrowserView, AlbumCardView, AlbumDetailView, AlbumIdentityHeader, AlbumTrackList, AlbumCreditsView |
| Editing | AlbumEditDraft, AlbumEditorView, OtherTitlesEditor, ContributorDraftEditor, ArtworkViewer |
| Add/review | AddAlbumCoordinator, PhysicalAlbumEntryView, ReleaseSearchView, ReleaseComparisonView, ImportReviewView |
| Playback | MiniPlayerView, NowPlayingView, QueueView |
| Organization | ContributorDetailView, LocationBrowserView, BoxSetDetailView, PlaylistDetailView, PlaylistTrackPicker |
| Settings | SettingsNavigation, individual category views, LibraryIssuesView |

Keep transient draft/navigation state in UI-specific observable models. Keep use cases in LibraryStore/application services; keep SQL and transactions in MusicDatabase. Do not spread database handles into the new views.

Source map:

- Sources/MusicLibraryMac/MusicLibraryMacApp.swift: existing shell, screens, editors, helpers.
- Sources/MusicLibraryMac/PhysicalAlbumMusicBrainzLookupView.swift: existing physical release search/detail composition.
- Sources/MusicApplication/LibraryStore.swift: catalogue use cases, managed artwork, import, publication, playback resolution.
- Sources/MusicApplication/MusicBrainzMetadataProvider.swift: provider query/preview models.
- Sources/MusicApplication/PlaybackController.swift: player lifecycle and queue integration.
- Sources/MusicPersistence/SQLiteDatabase.swift: transactional catalogue access.
- Sources/MusicDomain/Album.swift and CatalogueContent.swift: edition, aliases, credits, tracks, artwork.
- Sources/MusicLibraryPadShell/PadLibraryView.swift and MusicReadOnlyClient: later companion changes.

Required data work should be narrowly scoped:

1. Add batched album/track display summaries rather than repeated per-row reads.
2. Derive playable/FLAC candidate availability from catalogue assets and root state, with actual verification deferred to the action.
3. Add typed structured release media before optional track creation.
4. Audit existing alias update, cover selection, credits update, and queue APIs before introducing new ones.
5. Prefer one transaction for Save of an album draft spanning identity/aliases/credits/location, avoiding partial saves on Cancel/failure.
6. Reuse existing tables when possible; schema migrations require compatibility tests and documented snapshot implications.

Existing safety protections to retain: Mac-only catalogue writing, local SQLite, root-relative assets, authorized security scopes, offline roots not treated as deleted, explicit matching, no automatic retagging, verified archive/restore/reset, FLAC backup/journal protections, latest-selection playback generation checks.

### 12.16 Ordered milestones and completion gates

Work on one milestone at a time. A passing build is necessary but does not demonstrate a beautiful or usable screen. Each milestone must show visual evidence and a completed user journey.

| ID | Deliverable | Dependencies | Completion gate |
|---|---|---|---|
| R0 | Connected native design compositions with safe fixture data; token/layout definitions | Current baseline | Library → album → edit/add navigation demonstrated at compact/regular widths; long titles, sparse data, many credits and physical-only examples shown |
| R1 | Extract focused components; two-column navigation and real Settings routing skeleton | R0 | Back/context restoration works across Albums, locations and contributors; no stale album when changing destinations; no service behavior regressions |
| R2 | Album page, Other titles, readable credits/details, track reading/edit modes, artwork viewer | R1 | All identity information placed together; no duplicate cover controls; physical/offline/partial states correct; edits and cancellation work |
| R3 | Album library/search, batched artist and availability summaries, filters | R1–R2 | Cards show artist; filters reflect actual ownership/source; large fixture library remains responsive; empty/no-match states actionable |
| R4a | Unified physical workflow using current title/artist lookup and manual path | R2 | Find → review → location → save → open album; no nested modal maze; empty-row/validation behavior resolved |
| R4b | Barcode/catalogue/release-URL lookup, duplicate suggestions, optional structured track creation | R4a | Exact-release parsing/query tests, multi-disc fixtures, transactional rollback, no digital assets for physical tracks, failed cover save recovery |
| R5 | Import review workspace and attachment from an album | R2, shared R4 review components | Add/link/skip, mismatch explanation, resume/retry, existing metadata preservation, source file safety verified |
| R6 | Player identity, expanded player, queue/lyrics routes | R3 display summaries | Correct cover/artist during rapid selections, compact controls usable, queue semantics tested, no playback lifecycle regression |
| R7 | Contributor/location/box/playlist browsing and organize flows | R1–R3 | Albums navigable from each; playlist adds in place; reorder accessible; placement guards preserved |
| R8 | Complete Settings categories, issues, onboarding, recovery wording | R1 | Every category/action works; publication vs backup distinctions clear; guards and recovery paths verified with disposable fixtures |
| R9 | Whole-app visual/accessibility/performance pass and delivery | R2–R8 | Acceptance matrix below passed or explicitly reported blocked; sequential package verified; handoff records exact next boundary |
| R10 | iPad follow-on design/implementation | Stable Mac; snapshot capability audit | Read-only behavior and cache/offline/connection flow verified; separate device validation status reported |

R7 location checkpoint (7 October 2026): parent-first location browsing uses full-path search and indented names, with exact-location standalone/box/boxed-album counts. Opening a location groups breadcrumbs, notes, child navigation, cover-led standalone albums and expandable ordered box contents. Album navigation retains the location workspace for Back. Responsive breadcrumbs fall back to a wrapping full path. Counts and members use active full-catalogue snapshots, independently of album search; one batched read per reload supplies box members. Existing placement, cycle and occupied-location deletion guards remain unchanged. Domain/integration checks cover hierarchy, defensive orphan/cycle visibility, exact-location separation, read-only ordering and refresh after deletion/restoration/removal. Next: box-set browsing and organization; playlist flows follow. Native evidence/limits are in HANDOFF.

R0 should use native previews or a dedicated fixture-backed showcase that never starts the live LibraryStore or reads personal Application Support. If a safe visual harness does not exist, make its isolation explicit before running it. Do not substitute an HTML imitation as proof of native layout.

When a build is authorized, routine design choices follow this specification. Present R0 visual evidence and continue within the authorized scope; seek clarification only for a materially new product decision or a real ambiguity. Do not require repeated approvals for each spacing/label choice.

### 12.17 Validation and acceptance matrix

Use disposable fixture catalogues, generated/local test images, and stubbed provider responses. Do not use the user's live catalogue as a test fixture. Real NAS endurance, actual DAC behavior, and iPad device checks remain separately reported.

Required fixture set:

- Sparse physical-only album with no artwork/tracks.
- Complete digital album and mixed physical/digital album.
- Two editions with the same title/artist and different pressing details.
- Chinese/Japanese title plus translated and romanized other titles.
- Long classical title with composer, conductor, ensemble, many soloists, and multiple discs.
- Compilation with explicitly recorded Various Artists.
- Offline root, missing asset, partial album, unsupported write-back format.
- Album in a box with inherited hierarchical location.
- Empty and large playlist; large library around 1000 albums using synthetic metadata.
- MusicBrainz zero results, incomplete media detail, unavailable cover, timeout, and stale response after selection changes.

| Journey | Observable pass condition |
|---|---|
| Find by other title | Search returns correct album; variant is readable near title; no new album created |
| Browse/back | Grid/list/filter/search/scroll context restored from album and contributor routes |
| Edit identity | Main/other titles and credits editable together; Cancel writes nothing; invalid draft shows specific errors |
| Physical save | Title/credit/location sufficient; extra blank row does not block; save opens new album |
| Physical tracks | Structured multi-disc listing saved only if selected; zero digital assets/playable actions created |
| Duplicate suggestion | Correct pressing evidence shown; user can open existing or intentionally add another edition |
| Link files | Pairing reviewed; mismatch refused; successful attachment idempotent and metadata preserved |
| Artwork | Change action obvious; chosen front persists; viewer source details accessible; originals unchanged |
| Playback | Correct identity, progress and queue; no late request wins; offline failure understandable |
| Organization | Add/reorder/remove works; box removal preserves album and requires correct placement |
| Settings | Every category changes content; no dead category labels; reset/restore guards retained |
| Resize/accessibility | No horizontal overflow/overlap; usable keyboard focus and screen-reader labels; no color-only status |
| Safety | Browsing does not change catalogue revision; source checksums unchanged except explicit isolated FLAC-write tests |

Automated tests should cover meaningful behavior: draft normalization, numeric validation, summary derivation, navigation restoration/stale-response handling when practical, provider parsing, transactions, duplicate suggestion evidence, queue semantics, and existing safety regressions. Do not add tests that simply assert view label strings or mirror trivial layout code.

Run focused tests while implementing. At delivery, run repository-required swift build, swift test, swift test -c release, and git diff --check. Reuse successful results until relevant code changes. Capture native visual evidence at the three target sizes and note what was actually inspected. Include editor, menu, empty, loading, error, and success states, not just an attractive populated album.

No release claim based solely on compilation or screenshots of old binaries. Package via Scripts/package-mac-app.sh, advance the next sequential version only for an actual app delivery, check plist/signature, and verify the installed executable matches the packaged executable if installing. Documentation-only planning does not bump a version.

### 12.18 Handoff and execution instructions for Luna

For each milestone, record in HANDOFF.md: completed behavior, actual files changed, tests/visual evidence, remaining limitations, and exactly which milestone comes next. Keep this section as the product specification; do not duplicate progress diaries here or in AGENTS.md.

Suggested implementation prompt:

> Implement the Music Library redesign in BUILD_PLAN.md section 12, beginning at the next unfinished milestone in HANDOFF.md. Read AGENTS.md and IMPLEMENTATION_SPEC.md first. The current app and its safe services are the baseline; do not restart the original project phases. Build connected native fixture compositions for R0, then implement the milestones in dependency order. Follow the specified navigation, title/other-title grouping, browsing/editing separation, physical entry and import flows. Preserve all catalogue, artwork, playback, and source-file safety invariants. Validate real native layouts at compact and wide sizes, use isolated fixtures, and report what was actually verified. Keep changes incremental, update the canonical handoff, and deliver a sequentially versioned app only after the applicable checks pass.

If the user asks for only one milestone, stop after completing that milestone and its handoff. If the user asks for the whole Mac redesign, continue R0–R9 without treating each routine milestone as a new permission request. R10 and deferred provider/audio features do not become included automatically.

Design references used for hierarchy and navigation principles:

- [Apple Layout](https://developer.apple.com/design/human-interface-guidelines/layout)
- [Apple Sidebars](https://developer.apple.com/design/human-interface-guidelines/sidebars)
- [Apple Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)

These are guidance, not evidence that the app already implements or has passed the proposed design.
