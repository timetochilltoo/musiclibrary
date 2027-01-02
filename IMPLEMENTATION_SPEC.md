# Music Library — Implementation Specification

Date: 22 September 2026
Companion document: [BUILD_PLAN.md](BUILD_PLAN.md)

Operational continuation guide: [HANDOFF.md](HANDOFF.md)

This document turns the product plan into implementation-level guidance. It intentionally specifies the complicated logic so a coding agent does not have to infer core behaviour while writing the application.

## Implementation status

Repository: `https://github.com/timetochilltoo/musiclibrary.git`
Current baseline: inspect `main` with `git log --oneline -5`; [HANDOFF.md](HANDOFF.md) is the operational status record.

Completed and verified:

- Companion album browsing offers Automatic, Grid and List in the toolbar. Automatic uses the adaptive artwork grid at regular width and falls back to the list for compact width or accessibility text sizes. Explicit choices are device-local. Both layouts share album selection, search, favourites, recently played grouping, and the verified local cover loader.
- The companion library's bottom safe-area inset shows the shared playback controller's current track and Pause or Resume action. Audio opening and cancellation are available from the same bar. Pause from either the bar or album detail saves a usable playhead in the device preference store.
- The playback controller takes the originating album ID and display title when audio starts successfully. The bar uses the current snapshot's title and offers a shortcut through the shared album route. If the album drops out of the snapshot, the bar keeps the captured title and playback controls.
- The playback bar resolves artwork from the playing edition in the current snapshot and reuses `PadAlbumCover`, including its verified local loader and music-note placeholder.
- The companion controller publishes elapsed time and duration from the active audio player through its existing position sampler. Only the scrubber subscribes to timing updates, so the album browser avoids a redraw every second. The scrubber previews drags locally and commits on release. Each seek checks the active audio session ID and updates the device-local resume position, with zero clearing it.
- Previous and Next select the nearest track with a mapped asset within the current disc. The existing audio-open flow restores that track’s saved position and saves the outgoing playhead when the replacement starts. Each control is disabled during an open or when its direction has no mapped track.
- Successful completion clears the finished track’s local resume position and can start the next mapped track on the playing disc from zero. The controller accepts that continuation once. A manual open or stop supersedes it. Interruptions retain their existing resume and retry behavior.
- Play Disc selects the first mapped track in the chosen disc’s published order. It uses the normal track-open flow with no resume offset and clears the selected track’s saved position after a successful start.
- iPad album detail highlights the row matching the shared player’s active track ID. It shows Playing with Pause or Paused with Resume. The active row uses the same player controls as the playback bar, including when the mapping has gone offline.
- The album-detail toolbar offers Jump to Active Track when the displayed album contains the active track. The action scrolls the list to its stable track ID and respects Reduce Motion.
- The playback-bar album route carries the active track ID at the time of navigation. Album detail centers it on entry when the ID is present in the current snapshot. The regular Albums route omits the initial track target.
- For multidisc editions, the playback bar prefixes the album subtitle with the published disc number. It resolves the disc by active track ID using the same lookup as Previous and Next.
- Stop saves the active track’s local resume position and cancels any pending replacement open. Stopping clears the active audio session and its scrubber. A position at the beginning clears the saved resume entry.
- The iPad playback bar stacks the track information and transport at compact width or accessibility Dynamic Type sizes. Accessibility sizes use the cover thumbnail’s space for the titles. Its transport buttons retain 44-point targets, and the timeline spans the available width in both layouts.
- In iPad album detail, an inactive track with a positive, finite saved position shows Resume. The existing audio loader validates the offset against the duration of the file it opens.
- A track with a saved position has a playback options menu with Start Over. It uses the same restart flow as Play Disc. The saved entry clears once the selected audio starts and survives an open failure or cancellation.
- The inactive track’s Resume action shows a secondary timestamp from the device-local position and exposes that time as the button’s accessibility value. Saved times of one hour or more include hours.
- The companion publishes Now Playing title, album, elapsed time, duration and rate on start, pause, resume and seek. End and stop clear the system entry. System Play and Pause use the same controller, and system Pause saves the local resume position.
- On iPadOS 27, the companion observes system audio-session deactivation. Earlier versions use the beginning of the audio interruption notification. Both paths cancel a pending audio open or automatic advance, pause the active player, save its last usable position, and update Now Playing to rate zero. Playback resumes on explicit request.
- An audio route change with the previous output unavailable uses the same pause and resume-position path. Connection and route-override notifications leave the player in its current state.
- The system Now Playing timeline uses the companion’s shared seek flow. Its command is enabled only for an active, seekable session. Each handler captures the session ID so a delayed request cannot move a replacement track. Seeking preserves the play or pause state and saves the local position, with zero clearing it.
- System Previous and Next share the in-app mapped-neighbor lookup and replacement flow. Command availability follows the active disc and pending open state. Replacement requires the original audio session ID, so delayed commands cannot move a newer session.
- System Stop uses the in-app save-and-stop path. Its command is enabled for the active audio session, including while paused. A delayed Stop for a retired session is ignored.
- System Play/Pause toggles the active session through the existing pause-and-save and resume flows. It is disabled when playback clears, and commands for retired sessions are ignored.
- iPad Now Playing loads the active album’s cover through the companion cover cache. Transport updates retain the cover within the same session. A playback change clears it, and a verified snapshot refresh reevaluates the reference. Cancelled, stale, missing, or unreadable covers do not replace current artwork.
- iPad Now Playing uses the playback album’s published artist credit as its album artist and display artist. It preserves the credit during transport changes and omits both MediaPlayer fields for an absent or blank credit.
- The companion renders verified offline covers in album rows and near the top of Album Detail. An actor-backed decoded-image cache shares successful loads by digest and byte count. Views request covers as they appear, and a successful refresh retries missing images even at the same catalogue revision. Albums with missing or unreadable covers use the same placeholder.
- Companion refresh validates thumbnail references, reuses verified local JPEGs, and stages missing bytes before committing the cache manifest. It repairs covers from the current publication, rolls back newly created cover files on local activation failure, and purges obsolete regular files after successful activation. Local catalogue opening is independent of cover health.
- Mac snapshot publication captures selected managed front covers with the scoped catalogue. It stages bounded JPEGs without copying source metadata and verifies the shared files before activating the manifest. Thumbnail cleanup preserves references from the current and retained JSON payloads. Companion verification and rendering are the next slices.
- Companion v1 album rows accept an optional `albumArtist` display string. The snapshot export and Mac browse summaries share the batched album-artist credit query, including credited names and position order. The iPad shows the field in Albums and album detail, and includes it in search. This field is scoped to published albums. The snapshot currently carries no cover bytes or Mac artwork paths. Selected front covers remain Mac-local catalogue references.
- The Pad shell opens its verified cache into an Albums workspace and presents connection setup and local activity in a separate Settings sheet. The sheet hosts its folder importer and clear-data confirmations. The shell keeps ownership of refresh, playback, bookmarks, and preference state across presentation and dismissal. Browse shows an explicit update action or refresh progress when applicable.
- Companion v1 snapshot JSON adds an optional `playbackRoots` array for NAS / iPad roots. Each entry carries the existing ID and a display name when suitable for sharing. The projection excludes Mac paths, bookmarks, volume identifiers and Mac-only roots. The Pad shell lists the published roots directly and saves mappings against their IDs. Legacy snapshots infer unique choices from asset references. Saved mappings outside the current snapshot stay available for removal.
- Companion playback samples the current playhead in memory. A decode error, unsuccessful finish or failed resume retires the active player and emits the last usable position for device-local persistence. A failure with no usable sample preserves any existing saved position. Successful completion clears it. Callbacks for a retired player leave current playback alone.
- Companion audio opening validates paths, opens the AVAudioPlayer, seeks to the requested resume position and prepares audio on a serial background queue. The main actor admits one open per controller, adopts the prepared player only if the request is still active, and records the previous track's position at successful handover. Cancellation discards the result after any outstanding filesystem call returns. The prepared audio object owns the security-scoped grant until release.
- Companion playback checks saved SMB music roots off the main actor and distinguishes offline mappings from unmapped roots. Checks preserve the stored mappings. Album rows use the checked root states, and the player holds security-scoped directory access for the lifetime of an opened player. It tries the next eligible mapped asset when opening a file fails.
- Companion source recovery opens the verified cache before resolving the saved folder bookmark off the main actor. The source store holds security-scoped access during bookmark creation and directory validation. It renews a resolvable stale bookmark only if it still matches the stored selection. An unavailable bookmark is retained for foreground or manual retry, and the UI offers reselection without touching the catalogue.
- The iPad shell opens its local snapshot and checks published manifests off the main actor. `SnapshotRefresh` accepts one manual refresh at a time, holds security-scoped access through verification and activation, and returns the decoded verified payload to the main actor. The displayed catalogue and local listening preferences stay in place while work is pending. Superseded manifest checks cannot update the indicator. Saved track positions load in one read from device-local preferences.
- Companion cache retention runs after verified payload activation and atomic manifest replacement. It keeps the active payload and best-effort removes obsolete numeric and content-addressed regular files from the local snapshot directory. Failed and skipped refreshes skip pruning. The client refuses its cache directory as a source and serializes activation with local catalogue reads within the process.
- Companion manual refresh can repair missing or damaged local data at the exact publication number and checksum recorded in the active manifest. The source payload passes checksum, format and schema validation before installation.
- Companion snapshot activation records a device-local fingerprint of the selected folder path with the cache manifest. Sequence comparison is scoped to that source. Cached payload names are derived from verified content, so two shares can use the same remote filename. A replacement is decoded and validated before its manifest is atomically activated. Legacy numeric caches remain readable.
- RA4 successful restore and committed reset invalidate pending snapshot freshness independently of SQLite revision. The v1 manifest revision orders publications at a destination and its optional catalogueRevision names the captured SQLite revision. The companion compares manifest sequences and installs the manifest bytes it verified. Published JSON uses the v1 companion schema version 10 independently of SQLite migrations.
- RA4 catalogue admission publishes phase changes. The Mac window uses them for maintenance and retry feedback, and Settings shows when the active transfer is still waiting for ordinary work to finish. The Debug-only maintenance fixture performs real restore against a temporary catalogue.
- RA4 both restore paths use a checked truncate WAL checkpoint and explicitly close the old SQLite handle before file replacement. Busy checkpoint or failed close leaves the live connection in place. Closed actors refuse reads and writes; rollback explicitly closes a replacement connection before restoring files.
- RA4 master backup creation reads the revision from the immutable SQLite copy before final naming and manifest publication. New backups report the captured revision even when live edits surround the backup. The existing backup format and verification path remain compatible.
- RA3 explicit FLAC write-back requires the approved preview's installation identity and holds ordinary admission through the awaited backup, source replacement and journal worker. One writer per store can run at a time. Maintenance drains an active writer, including after caller cancellation.
- RA3 destructive Settings confirmations retain the catalogue installation they were reviewed against. Permanent album and playlist removal check it inside ordinary admission. Cleanup, reset and both restores check it after the transfer queue wait and before staging or recovery work.
- RA3 deferred MusicBrainz, physical entry, relink and catalogue file-picker actions carry their originating installation identity to the store. The store validates it under admission before downloads, bookmark changes, scan start, managed copies or SQL writes.
- RA3 session-local catalogue installation identity changes on successful restore, committed reset or incomplete rollback. The Mac clears catalogue routes, open drafts and player presentation caches while keeping the playback controller and Settings transfer state. An import attachment review carries the installation identity into the admitted write, which refuses stale reviews independently of revision.
- RA2 database-only restore verifies an independent staging copy against the backup manifest, then drains ordinary operations. It checkpoints and verifies the retained previous database and holds exclusive admission through installation or rollback and publication. Current artwork and audio remain in place. Incomplete rollback closes ordinary admission for review.
- RA2 complete archive restore validates and stages the selected archive under the transfer queue, then reserves exclusive admission through verified recovery capture, database and artwork replacement or rollback, and publication. A failed rollback retains the verified recovery archive and enters review-required state.
- RA2 catalogue reset reserves exclusive admission across verified recovery capture, managed artwork displacement, the root-preserving reset transaction, rollback if needed and final publication. A rollback failure retains the verified archive and closes ordinary admission for review.
- RA2 catalogue cleanup reserves exclusive admission after its transfer queue turn. It captures and verifies its recovery archive, checks cancellation before the transaction, and awaits refresh under the same context after commit.
- RA2 complete archive export and local recovery archive creation reserve exclusive admission after their transfer queue turn. The staged SQLite payload supplies the archive revision and artwork paths via a read-only immutable connection. The scope currently ends at archive publication, before surrounding destructive operations continue.
- RA2 queued snapshot and master-backup capture acquire the transfer queue before ordinary catalogue admission. Snapshot capture releases admission after producing the revision and JSON values. Master backup holds admission through the awaited detached worker. The queue remains held through publication, retention and status updates.
- RA2 cleanup preview, FLAC tag-write preview, and JSON and CSV exports use catalogue admission. Tag preview reuses its context for per-track playback resolution and root refresh. Exports hold admission through the atomic destination write. Explicit FLAC execution has its separate backup and journal policy.
- RA2 missing-asset confirmation and reference removal and relink proposal creation, application and dismissal use catalogue admission. Relink work holds one scope through root refresh, scoped replacement checks, database writes, availability refresh where applicable, and publication.
- RA2 album creation and explicit artwork import and migration hold catalogue admission through managed file work, catalogue writes, rollback cleanup and refresh. Physical album entry and import review share the managed provider cover downloader while retaining their existing request headers and database workflows.
- RA2 import metadata selection save and application use catalogue admission. Applying a provider cover holds admission through download, managed copy, selection and proposal writes, and any album cover registration and reload.
- RA2 import proposal decisions and composite preview use catalogue admission. The shared folder artwork lookup uses the caller's admitted database. Confirmation and attachment retain admission through reload. Temporary SQLite coverage checks blocking and drain during confirmation publication.

- RA2 import metadata analysis uses one catalogue admission scope through root refresh, extraction, candidate writes and proposal rebuild. Direct review readers acquire admission before database capture. Temporary SQLite coverage checks drain and refusal around an unavailable source root.

- RA2 import scan startup holds admission through root refresh and batch creation, then transfers it to the completion task. The detached worker retains its database through writes and reconciliation. Admission releases after worker exit, final publication and progress cleanup. Cancellation can signal the worker during drain.

- RA2 fingerprint verification holds catalogue admission across root refresh, job selection, detached hashing, result persistence and reload. A temporary SQLite regression gates the worker and final refresh to verify maintenance drain and refusal of a second request.

- RA2 storage root registration, edits, permission renewal and removal use catalogue admission through reload. Folder recovery manifest reads borrow the database after admission. Library health reuses one context for root access refresh, asset availability checks and reload, with a temporary SQLite regression for maintenance drain and refusal.

- RA2 playback queries and URL resolution use catalogue admission. Disc and playlist lookups reuse their admitted database for member and asset reads. Root access refresh takes the same context through status writes and reload or acquires its own scope for a direct call. Temporary SQLite regressions cover both disc and playlist lookups draining across a root status change and reload.

- RA2 album lifecycle edits and lyrics mutations retain catalogue admission through reload and active search. Embedded metadata and direct lyrics readers acquire admission before database capture. Now Playing lyrics retains one scope through both track and lyrics reads. The temporary SQLite regression verifies that maintenance waits for album deletion to finish refreshing and that lyrics remain available after restoration.

- RA2 playlist edits and direct item reads use scoped catalogue admission. Lifecycle edits, single and batch additions, item removal and all three reorder overloads retain admission through reload and active search. The existing database transactions, expected-order checks and item IDs remain the basis for retry and reorder behavior. See [the migration inventory](CATALOGUE_USE_MIGRATION.md) for the remaining holders.

- RA2 box-set and location operations use scoped catalogue admission. Box lifecycle and album-placement edits retain the scope through reload and active search. Location creation returns its saved record from that scope. Box membership and album placement queries borrow the database after admission. Temporary SQLite tests cover drain, refusal and resumed placement. See [the migration inventory](CATALOGUE_USE_MIGRATION.md) for the remaining holders.

- RA2 detail operations use scoped catalogue admission for disc, track, alternate-title and contributor mutations. The shared edit helper retains ownership through reload and search. Direct readers now cover credits, alternate titles, contributor albums and artwork records. See [the migration inventory](CATALOGUE_USE_MIGRATION.md) for coverage and remaining work.

- RA2 first LibraryStore integration: `withCatalogueUse` validates admission/context before database capture. Public reload/search own scopes through structured reads and publication; private context-taking helpers allow an admitted album update to finish its nested reload/search while maintenance drains. Disc/track reads also use the scoped helper. Search admission failure reports locally without adopting the rejected term, and existing generation/cancellation guards remain. Temporary SQLite regressions cover these five migrated methods, held query cancellation, validation/provider errors and missing/foreign-context refusal. [CATALOGUE_USE_MIGRATION.md](CATALOGUE_USE_MIGRATION.md) inventories all public declarations and remaining holders. Production recovery does not reserve the coordinator; broader migration/epochs/exclusion remain incomplete. Latest app stays 0.72.

- RA1 isolated CatalogueAdmission: internal main-actor scoped operations share admission; queued maintenance synchronously closes new admission and waits for all admitted scopes. Maintenance owners are FIFO, including after cancellation removal, with no ordinary-admission gap between grants. Contexts validate owner/membership and allow explicit nested helper reuse, then expire; no TaskLocal bypass or installation epoch is added. Waiting cancellation refuses entry, including a grant race; active ownership lasts through awaited detached work and body unwind. The exclusive owner can require review, refusing queued/new work while retaining its cleanup context until return. No automatic reopen from review or forced worker interruption. Nine lifecycle tests exercise the state machine; RA2 now starts partial ordinary-use integration, with production maintenance reservation absent and broader audit gaps open. Latest production artifact is still 0.72.

- R8 recovery writer-admission audit: [RECOVERY_WRITER_ADMISSION_AUDIT.md](RECOVERY_WRITER_ADMISSION_AUDIT.md) maps confirmed uncoordinated LibraryStore edits/readers, managed artwork, scans and metadata/fingerprint workers. It distinguishes SQLite backup integrity from coherent archive capture, and dropping the store database reference from draining all actor holders. Data-loss/error interleavings are inferred, not reproduced. Existing 19 recovery/queue tests passed; no production fix, new schema or artifact. Proposed RA1 is an isolated admission coordinator; broader integration must cover every database/artwork user before any global-exclusion claim. FR2 remains deferred.

- FR1 accessible result identity (0.72): FolderRecoveryPreview marks the sheet/results/file paths as headings and gives each hash disclosure an outcome/path label plus a path-specific identifier on its title. Expanded content retains separately labelled expected SHA-256 per reference and computed SHA-256, including absent-hash messages; singular reference grammar is corrected. Applying labels to the DisclosureGroup itself was rejected during native QA because SwiftUI propagated them to content. Final light native AX checks preserve values and independently target two files. Return/Escape passed; full Tab traversal and spoken VoiceOver are not claimed. Debug fixture controls report NSApp.isFullKeyboardAccessEnabled (off on the test host) without changing preferences. No service/schema/write changes.

- FR1 disposable real-file acceptance: Debug-only FolderRecoveryFileFixture seeds five asset references through MusicDatabase import APIs without scanning or metadata extraction, then marks its temporary original root offline. Known fixture baselines produce real verified/different/unverified/missing/unsafe outcomes. The preview uses its native picker, production security-scope factory and verifier, with an extra exact-disposable-directory selection guard; no permission bypass or generated report is used. Native light-mode hashing/retry/hash display/symlink refusal and final manifest/byte/sentinel integrity passed. Launch guards refuse the new flag in Release. Tests cover actual hashing, unchanged captured state and unrelated URL/bundle refusal. No production package/version or schema change; latest app remains 0.71. NAS/remount and full accessibility are still unverified.

- FR1 synthetic preview acceptance: Debug-only FolderRecoveryPreviewFixture generates eight outcomes over ten references, including repeated CUE and contradictory hashes. A dedicated navigation-bundle guard and internal temporary-child lease refuse other URLs. Controlled suspension ignores cancellation until Release Worker, testing drain-before-retry and superseded-result suppression without candidate reads, SQLite or real OS grants. Standalone FolderRecoveryFixtureWorkspace injects the production preview/session, disables its real picker and exposes synthetic mode/progress/release controls. The launch flag fails closed in Release. New tests cover factory/URL boundaries, reports/rechecks, retry and disposal/drain; compact dark native checks cover grouped results, historical messages, cancellation, selection change and Return/Escape. Real nonempty picker/verifier integration and full accessibility remain open. Latest production artifact remains 0.71.

- FR1 Mac preview UI (0.71): MusicFolderScanControls exposes Review Replacement Folder for unavailable roots. FolderRecoveryPreview owns its session with StateObject, imports a folder without starting verification and cancels on close/disappearance. Fixed header/footer surround scrollable context, progress and all grouped outcomes with counts, per-path details and expandable expected/read hashes. Catalogue freshness is explicitly historical, and empty references never imply a match. No Apply, association write, scan, replacement bookmark or source mutation is added. Compact light native chooser/empty-result acceptance passed; mixed outcomes, slow cancellation, dark mode and full keyboard/VoiceOver remain pending.

- FR1 FolderRecoveryPreviewSession backend: a main-actor observable session makes selection inert and explicit Verify own a captured manifest, balanced security scope and cancellable worker. Admission remains closed until cancelled work drains. Selection/run identities discard late progress/results; a newest-only stream bounds queued progress. Completion compares a fresh full manifest, including hashes, and records unchanged, changed or unavailable freshness without discarding historical evidence. Session disposal cancels without retaining the session across worker waits. Internal permission fixtures are restricted to temporary child directories; production has no bypass or persisted replacement bookmark. No schema, UI or association writes. Equality is established only at completion recheck, not continuously; native grants/NAS behavior and UI remain pending.

- FR1 FolderRecoveryVerifier backend: detached, cancellable read-only verification over an immutable plan. realpath avoids macOS /var alias normalization before strict no-symlink root opening; relative components use descriptor-anchored no-follow opens. Regular files are SHA-256 hashed in 256 KiB chunks with identity/size/mtime/ctime and path re-open checks. Candidate-root replacement invalidates the report; cancellation throws without returning partial evidence. Preflight-unverified/unsafe/conflicting groups are not opened. All referenced symlinks are conservatively rejected. Progress/report values are Sendable and retain reference/CUE links. Caller owns security scope; no bookmark, database, UI or path-writing changes occur. Blocked filesystem calls are not forcibly interruptible, and reports may become stale.

- FR1 recovery manifest/preflight foundation: MusicDatabase.folderRecoveryManifest uses a deferred read transaction to capture one root, catalogue revision and all its asset references, retaining track/CUE links and expected hashes. Only a SHA-256 bookmark digest leaves persistence. LibraryStore exposes a read-only use case without refreshing access. FolderRecoveryReferencePlan groups exact relative-path strings and classifies ready-to-verify, unverified, unsafe and conflicting-hash evidence. It does not access candidate files, resolve symlinks, hash media or return verified results. No schema, UI, path-writing or client payload change is added. See FOLDER_RECOVERY_PLAN.md for remaining verifier/UI stages.

- R8 renewStorageRootAccess accepts only the same standardized registered path, obtains selected-folder security scope, checks directory/known volume UUID and creates a fresh bookmark. MusicDatabase.renewStorageRootBookmark updates only bookmark/access fields under an expected-path transaction; revision increments only after one matching row is changed. Root identity, scope, name, volume and relative asset references are preserved. MusicFolderScanControls exposes Renew Access with local progress/failure/success and no automatic scan. Tests use opaque fixture bookmarks for persistence, not actual OS permission grants. Relocated folders, absent volume identity and cross-operation catalogue exclusion remain distinct limitations.

- R8 MusicFolderScanControls extracts scope/scan actions from StorageRootList. It owns per-row startup/access/error state, reads active batches and progress from LibraryStore, distinguishes initial scan/rescan and links active/latest batch review. A successful start invokes the shell's existing import route. No SQL or scan service changes; this is a local UI guard, not global scan serialization. Existing root header/context actions remain. Debug registered-folder mode can inject a clearly synthetic local startup error through the same helper without a service/file call.

- R8 scan-entry presentation: ScanRootPicker is a standalone Mac view with registration/review guidance, unavailable-folder instructions and selectable task-local startup/file-selection failures. One startup helper owns busy admission, callback and dismissal. Albums supplies a callback selecting the new import batch; attachment's existing callback is preserved. No scan service/SQL/admission guard changes. Debug --registered-folder-fixture creates only a temporary empty root with deliberately stale available state and no bookmark; permission recheck refuses before batch creation. Release refuses this fixture flag.

- R8 first-run album entry: AlbumLibraryEmptyState extracts two adaptive starting cards from the album shell. Physical entry retains AlbumEditor; digital entry routes to Music Folders if no root exists and to ScanRootPicker otherwise. Empty folder setup explains the toolbar permission action and later Scan/review step. Search/filter no-match remains separate. Debug navigation can start with an empty temporary store through --empty-library-fixture; fixture composition does not invoke live startup, registration or scanning.

- R8 partial rollback acceptance: internal temporary composition can stop rollback after restoring the database or artwork, before reopening. Archive cases retain the checksum-verified complete recovery archive and any remaining rollback artwork; database-only recovery points to the original already moved back into place. Tests inspect the original title, recovery locations and artwork, verify review-required messaging/refused edits and restore, and confirm queue release. These fixture-only hooks do not add restart recovery or automatic repair; normal composition cannot enable them.

- R8 move-aware rollback: archive restore tracks successful database/artwork displacements independently. Recovery checks each original at its expected location, restores only moved items and preserves unmoved artwork; ambiguous/missing originals remain review-required. Database-only restore likewise reopens an untouched original if displacement failed, refuses absent database access before starting and uses UUID-suffixed retained recovery names. Temporary-only one-shot move faults cover archive database/artwork boundaries and database-only displacement; regression checks writable recovery/retry, separate retained backups and refusal of another restore while review is unresolved. No crash recovery or global scan/edit exclusion is implied.

- R8 artwork-copy interruption fixture: temporary recovery composition can inject a one-shot error after installing the database and writing only the first 128 bytes of the first artwork file. Normal archive installation still copies the complete artwork directory. Parameterized integration checks successful rollback/retry and failed rollback with retained verified originals, session review guidance and refused edits. Fixtures use the supported flat artwork layout and unchanged source-byte sentinels. Failures during original-file moves and process termination remain separate acceptance.

- R8 partial database-copy acceptance: internal temporary recovery composition can inject a one-shot failure after writing the first 128 database bytes. Both restore paths otherwise use the same FileManager copy operation. Four parameterized integration cases cover archive/database-only restore with successful or failed rollback: previous catalogue/artwork and source-byte preservation, writable recovery and retry, or retained verified originals with review-required state and refused edits. No production initializer/launch option enables this fault. Artwork-copy interruption and process restart remain separate acceptance.

- R8 cross-category recovery guidance: StorageRootList renders the session's retained review message in a selectable section for Sharing/Advanced, outside their disabled controls. It explains unavailable sharing/backup/maintenance actions. Advanced omits its status text only when identical to recoveryReviewMessage. Backup retains the existing once-only banner; legacy combined-category rendering does not add another banner. Category selection and existing state/SQL/service/confirmation guards are unchanged.

- R8 recovery presentation: Settings suppresses archive feedback only when its failure exactly duplicates recoveryReviewMessage, keeping the stable guidance and full recovery path once. Other failures and successful-rollback/retry feedback remain. Debug-only navigation controls seed synthetic RestoreRecoveryError outcomes on injected non-background stores without a live catalogue URL; normal stores refuse them. onChange feeds the existing SettingsTransferTasks error pipeline, including first category mount. No file/recovery operation is invoked, and synthetic controls/state compile out of Release.

- R8 typed RestoreRecoveryError carries restoredPreviousCatalogue/recoveryIncomplete, original failure, optional rollback failure and recovery URL. Both restore catch paths use checked file operations and strict sidecar removal; success requires reopening/migration and reload. Incomplete recovery retains recovery files, clears database access, publishes recoveryRequiresReview and reports the recovery location without claiming rollback succeeded. Settings disables affected file/recovery actions while leaving guidance/errors readable. Fixture-only one-shot rollback failure enables both incomplete branches in tests; normal startup cannot enable it. Preflight refusal is unchanged. This does not add restart/crash recovery or a manual repair wizard.

- R8 installation rollback integration: internal temporary recovery initializer accepts a default-false one-shot installation fault; private checking requires a configured fixture root. Public normal startup, preferences and launch arguments cannot enable it. Checks occur after copied archive database/artwork or database-only payload, before open/migration, inside existing rollback catch boundaries. Tests assert original live title/revision/artwork, released queue, verified complete pre-restore archive, writable recovered catalogue and successful retry. They exposed a retained local MusicDatabase reference in archive restore causing disk I/O error when rolling back. Archive restore now checks database presence and checkpoints via self without retaining the old connection across replacement; setting self.database=nil can release it before moving files. No global lock against unrelated scans/edits is implied. This covers a post-copy pre-open error, not rollback failure, partial copy or crash recovery.

- Standalone backup verification uses MusicDatabase.verifyStandaloneBackupFile (immutable file URI, SQLITE_OPEN_READONLY, integrity/schema checks). This supports self-contained WAL-header backups without creating required WAL/SHM state or migrating hashed bytes. It must not be used on a live catalogue/WAL pair. Existing verifyDatabaseFile keeps its prior read-only connection behavior and reports underlying SQLite integrity failures. URI construction encodes spaces/punctuation and refuses non-file URLs. Installed database copies still migrate normally; existing checksummed backups changed by older verification are not silently repaired or accepted.

- R8 reset/database-only restore integration coverage expands RecoveryTransferIntegrationTests with disposable catalogue/root/artwork/source sentinels. Public reset must reject nonexact RESET before recovery work, preserve registered root values and source bytes, produce a verified complete recovery archive containing the earlier album/artwork, then clear catalogue/managed artwork. Public database-only restore must recover the archived title, retain the prior valid database and leave current artwork/source bytes unchanged. Corrupt backup payload is refused before Recovery creation, leaving revision/title and queue usable. Tests exposed verification mutating its own checksummed payload by opening/migrating it: MasterBackupArchive.verify now uses the existing read-only integrity/schema checker. Migration still runs on the installed copy. Repeated verification must preserve exact payload bytes. Failure after installation begins remains separate acceptance.

- Debug dark appearance validation: navigation mode recognizes `--dark-appearance-fixture` through preferredColorScheme, combinable with compact/synthetic queue flags. It does not change system theme or normal/Release startup. Native inspection covered General, recovery activity, Health and unconfigured Sharing plus queue progression/idle and AX disclosure state. No production presentation change was needed from observed evidence; numerical contrast, dynamic error appearance and spoken VoiceOver remain unverified.

- R8 Settings keyboard commands: scene commands replace appSettings with Settings… (Command-comma) and add a Settings Categories menu with seven category shortcuts (Command-Option-1…7). A focused-scene callback lives on LibraryShellView; unavailable fixture/error scenes have disabled commands. Routing clears album detail, preserves the current category for the standard Settings command and selects explicit categories without invoking action buttons. No SQL/service behavior or focus/system preference changes. These direct routes supplement, rather than establish, full Tab/VoiceOver coverage.

- Debug compact acceptance fixture adds an optional exact 980 × 640 content frame only to navigation launch mode. Normal/Release sizing is unchanged. Native screenshots/AX verified compact recovery/activity readability and scrolling to expanded database options. Arrow/Return menu selection passed, but Tab/Shift-Tab did not establish a complete keyboard-only route under the current host configuration. No production focus fix is inferred from this partial result; keyboard/disclosure and VoiceOver acceptance remain open.

- R8 native activity validation: `--queue-activity-fixture` adds controls only inside the Debug navigation workspace. LibraryStore's Debug-only synthetic methods require an injected non-background store without a live catalogue URL, submit three held operations and release one at a time; they never publish, restore or mutate catalogue data. Automated stepping verifies unchanged revision and refusal on a normal store. Native AX/screenshots confirm progression and retained category state; idle hides the activity panel. No production UI/service change or new Release app version is delivered by this checkpoint.

- R8 recovery integration fixture: internal LibraryStore convenience initializer creates a migrated catalogue and managed artwork root in a validated temporary child, with background services disabled and start gate already completed. Recovery support paths resolve there; ordinary injected stores without a configured recovery root throw instead of falling back to personal Application Support. Fixture export/restore/publication reject outside and symlink-escaped paths before resource access. Fixture-local resources may use ordinary filesystem access; production retains security-scope checks. Fixtures refuse persistent sharing configuration and destination resolution. Tests exercise actual queued archive restore, restored artwork/catalogue publication, verified pre-restore recovery, tamper refusal and boundary guards. This does not validate install-failure rollback or real NAS access.

- R8 queue visibility: LibraryTransferActivity exposes active operation kind and FIFO waiting kinds as a Sendable/Equatable snapshot. LibraryTransferQueue emits snapshots at enqueue, execution start and completion/cancellation; LibraryStore publishes them via a weak callback in both initializers. Settings Sharing/Backup/Advanced show Running and Waiting separately. Local request spinners use submitted-request wording, so a waiting request does not claim active export/restore. This changes observability only, retaining queue ordering and service safeguards. An unstarted-store test verifies propagated active/waiting snapshots and idle after cancellation without files/preferences.

- R8 recovery/transfer exclusion: complete archive export/restore, database-only restore, catalogue reset and safe cleanup now acquire LibraryStore's shared transfer queue before accessing resources. Private helpers retain existing verification, local recovery, installation/rollback and reload within the queue turn; internal recovery archive creation does not reacquire the queue. RESET is checked before enqueue. Background transfers scheduled during reload wait behind the recovery turn. This excludes queued sharing/backup operations from recovery, not arbitrary scans, edits or source-file workflows. Entry-point regressions use an unstarted store and suspended injected writer, with no file access.

- R8 transfer service coordination: LibraryStore routes explicit-destination publication, manual/automatic publication and manual/daily database backup through one main-actor FIFO LibraryTransferQueue. The queue covers the full operation, including status/preferences updates and backup retention; private uncoordinated helpers avoid nested acquisition. Failure releases later requests, and cancelling a waiting request skips its writer without cancelling earlier work. Destination changes are refused while queued/running. Archive restore/export, reset, scanning and unrelated mutations are not globally serialized by this queue; recovery/background coordination remains pending. Existing destination access checks and formats remain unchanged.

- R8 complete-archive feedback extends SettingsTransferTasks with independent archive export/restore states. Both actions use the synchronous manual submission guard and the existing maintenance flag, released through defer on success/error. Restore selection is cleared after an attempted operation; Retry opens selection and confirmation anew. Cancel does not execute a task or erase prior feedback. Extracted recovery sections render operation-specific progress/error/success and retry labels instead of a shared success string/global error alert. Services, security scope, archive format, verification and recovery/rollback semantics are unchanged. This does not globally serialize background jobs.

- R8 explicit transfer feedback: `SettingsTransferTasks` is a main-actor, session-only observable coordinator with separate sharing/database-backup states and an injected async operation. It sets its running guard before creating a Task, rejects repeat/cross-category manual submissions, clears the previous action error on explicit retry and retains the other action's result. StorageRootList owns it independently of the selected Settings category; extracted sections show progress, selectable errors, success and retry labels. Manual errors remain local instead of requiring the global alert. Destination selection and archive/database restore/maintenance entry controls disable during explicit transfers; existing maintenance blocks new manual transfers. Database-only restore now sets the existing maintenance busy flag through success/failure. No service format, verification, retention, background scheduler, persisted preference or database changes. This coordinator does not serialize background jobs or all catalogue mutations.

- R8 Library Health route: General's health card is a labelled button into a dedicated Settings category, not the destructive Advanced section. Extracted `LibraryHealthIssuesView` groups the existing recorded issues in repair-priority order, sorts album titles with an ID tie-breaker and preserves issue/album identity. It explains that browsing is not a live file check; empty state makes the same distinction. Album links use full active catalogue IDs and the retained Settings-origin route; Music Folders opens existing explicit access/recheck controls. The original Settings workspace stays mounted and disabled while Health is shown so local recovery/busy state is not discarded. General/Playback summaries now describe current overview/export and DSF-cache capabilities; JSON/CSV copy distinguishes records from recovery archives/artwork/audio. Existing Advanced health/repair groups remain, and no new scanning, repair, persistence or preference behavior is introduced.

- R8 recovery/sharing presentation: extracted Settings sections put the complete database-plus-managed-artwork archive first, explain separate source-audio backup and show task-local archive success feedback beside the action. Presentation state captures successful export/restore feedback, not unrelated global cleanup/reset status; it is not a persisted backup-history record. Database-only backup is collapsed by default, states its exclusions and existing dependency on the sharing destination's MasterBackups folder, and keeps its configured-destination guard. Complete archive controls remain usable without sharing configured and disable while existing maintenance is running. iPad Sharing explains read-only publication versus recovery, uses Choose Sharing Folder/Update Shared Library/Retry Update, and collapses revision details while retaining destination, last-success timestamp and failure visibility. All callbacks still use existing selectors, confirmation and LibraryStore services; database-only confirmation now explicitly states artwork/audio are not restored. No archive formats, service verification, recovery archive creation, reset confirmation, retention or source-file behavior changed.

- R7 playlist secondary actions: extracted compact `PlaylistEntryActions` presents Play from Here, Show Album, Organize Tracks and confirmed entry-only Remove in listening mode. The menu has a fixed footprint, hidden extra indicator and track-specific help/accessibility label. Play retains selected-entry UUID resolution; Show Album reads the full active metadata/cache and uses the shell's retained playlist-origin album route, with active-album revalidation and disabled missing-metadata targets. Organize retains explicit movement/removal controls instead of duplicating the menu. Existing confirmation, busy guards and LibraryStore mutation boundary remain unchanged; no persistence, schema, queue or source-file behavior changes. Native drag acceptance from 0.50 remains outstanding independently of this presentation slice.

- R7 playlist drag reorder: Organize shows app-specific entry drag handles, before-row insertion highlights and an explicit end drop zone; Earlier/Later remain available. Payloads contain only playlist/entry UUIDs and the drag-start displayed order, not media/file URLs. Normal/busy mode and multiple/cross-playlist payloads are refused. The view checks its current order, then LibraryStore calls a new transactional before-target/end move. MusicDatabase revalidates active playlist, complete expected order, source/target membership and reader consistency before renumbering/journaling all changed positions. Self/unchanged drops are revision-free; stale/foreign/missing commands leave data unchanged and UI offers Refresh Contents. Duplicate track occurrences retain distinct entry UUIDs; successful movement normalizes deletion-created position gaps. No schema, audio, queue or source-media changes.

- R7 playlist Shuffle: header action resolves the active playlist through the existing playable-entry resolver and starts the controller with a randomized permutation before any audio preparation. Saved playlist order and catalogue revision are never shuffled. Controller uses original queue-position indices rather than track-ID filtering, retaining duplicate occurrences and each resolved URL/CUE tuple. Shuffle toggling keeps the current occurrence; turning it off restores the original resolved order at that occurrence without restarting audio. Normal Play replaces the queue in supplied order and resets shuffle as before; repeat mode is preserved. Original permutation mapping is session-local, not a new persisted queue format; restoration still uses its existing restored snapshot as the original baseline. Shared toggle fix also benefits album/queue callers; album Shuffle's existing first-track start is not redesigned. No schema, source-media or engine changes.

- R7 multi-track Add Tracks: checkbox selection persists across search with selected/hidden counts, Select Matching and Clear Selection. Initial submission captures stable `PlaylistTrackAddition` UUIDs in full catalogue browse order, independent of click order or search. LibraryStore submits one batch and reloads once. MusicDatabase validates active playlist, every active track and unique/owned entry identities in one transaction, appends the entire request and journals one revision. A completely saved matching request is a no-op retry; a partly saved request is refused for explicit review, never filled silently. Single-track callers delegate to the same primitive. The attempted request and selection/search controls stay locked for retry after failure; busy controls/dismissal remain guarded. No schema, source-media or playback changes.

- R7 playlist artwork/header: pure `PlaylistArtworkSelection` selects up to four existing selected album fronts in displayed playlist order, skipping absent metadata/fronts and blank paths and deduplicating album IDs. Browser/detail share `PlaylistArtworkView`: one full cover, two halves, three asymmetric tiles or four quadrants, with a playlist placeholder when none exist. The existing cancelled/path-guarded `AlbumArtworkImage` renderer handles file reads and unreadable-cover fallback; there are no provider requests or artwork mutations. Decorative covers are accessibility-hidden beside the accessible playlist name. Detail groups identity/totals above a responsive Play/Add/Organize action strip. Entry identity, mutations, status and playback behavior are unchanged. Native multi-cover, resize and appearance acceptance remains separate.

- R7 playlist recorded status/duration: track browse metadata now joins the same first asset by ID used by `playbackAsset` and its root status, without opening media. `TrackAudioStatus` prioritizes offline/permission roots and distinguishes absent assets, stored missing/invalid and unknown state. LibraryStore publishes it through the existing guarded metadata reload. `PlaylistBrowseSummary` totals per entry (including duplicates), omits empty totals, labels partial/unrecorded duration, counts recorded-available entries and guards integer overflow. Detail/browser/picker reuse catalogue-only values; they neither disable or alter playback resolution nor mutate asset availability. Complete duration is recorded metadata, not a guarantee of playable media; covers/multi-selection/Shuffle remain subsequent work.

- R7 playlist identity safety: `PlaylistPlaybackPlan` retains resolved entry UUIDs separately from track IDs until it selects the requested start index, then supplies the existing controller queue tuples with CUE bounds intact. The resolver requires an active playlist and preserves existing unavailable-entry skipping; missing selected UUIDs fail without duplicate fallback. A new adjacent-item reorder overload verifies active playlist, complete expected entry order and adjacency within a write transaction, swaps UUIDs, normalizes positions and records changed positions. Stale/nonadjacent/wrong-owner requests roll back. Existing absolute-position callers remain compatible. Playlist readers now propagate SQLite stepping errors. UI uses displayed ordinals and offers inline Refresh Contents after reorder failure. No schema, source-file or audio-engine changes.

- R7 in-place playlist Add Tracks: a read-only batched active-track/album metadata query supplies title, album, disc/track numbers and optional duration; LibraryStore publishes it under the existing reload generation guard independently of global Albums search. Rows show album artist from the existing album summary, explicitly labelled rather than misrepresenting a track credit. The single-selection picker captures a playlist and entry UUID, locks the attempted selection and supports idempotent retry across post-write reload failures. Persistence validates active target and track/album transactionally, accepts an already-saved matching UUID without another revision, and rejects UUID ownership collisions. Source assets and playback are unchanged. Catalogue-only missing metadata is not a claim about physical-file availability.

- R7 playlist foundation: searchable name rows show active-playlist entry counts; duplicate track entries remain separate item UUIDs. One batched read of active playlist contents joins existing tracks in stored order, with identifier/SQLite stepping guards. LibraryStore publishes contents under the existing reload-generation guard, independently of global album search. Detail reads the shared cache rather than performing an unguarded per-selection asynchronous read; Organize reveals existing movement/removal commands, removal confirms entry-only scope, and busy feedback blocks repeat mutations. Empty content is below the header, not overlaid on it; bottom spacing remains. Existing playlist playback resolution/queue semantics are unchanged. In-place adding, cover/artist/availability summaries, richer detail and comprehensive native acceptance remain subsequent slices.

- R7 Box Sets: extracted browser/detail use the full active catalogue and ordered `boxAlbumIDs` cache, not global album search or asynchronous detail-specific reads. Title/edition/full-path search preserves distinct IDs. Header identifies inherited location, count and first-member cover provenance; Organize reveals guarded earlier/later/removal commands. A new adjacent-member reorder overload validates expected active order and adjacency in the same SQLite transaction, then resolves the neighbor in the complete membership order (including deleted albums) through the existing position writer. Stale/nonadjacent commands roll back without revision changes; deleted memberships remain restorable. Existing absolute-position callers keep their semantics. Add/Move uses full-catalogue title/artist search, excludes current members and retains cross-box confirmation. Add/remove block duplicate submissions and dismissal while saving; removing requires exactly one destination/unknown choice and never deletes an album. No schema/source-media changes. Native acceptance details are in HANDOFF.

- R7 Locations: `LocationBrowseSummary` provides parent-first, sibling-sort-order traversal, full paths, cycle/orphan fallbacks and exact-location contents (no descendant roll-up). `LocationBrowserView` retains location/search state while the shell opens an album, shows child navigation and responsive breadcrumbs, and separates standalone albums from expandable ordered box contents. One read-only `MusicDatabase.boxAlbumIDs` query joins active albums/boxes per reload; LibraryStore publishes the ordered index under its existing generation guard. Counts use the full catalogue, not global album search. Existing rename/move/delete editors and database placement/deletion guards remain unchanged. No schema or source-media changes. Native evidence and remaining acceptance are recorded in HANDOFF.

- R7 contributor browsing: `MusicDatabase.contributorAlbumRoles` reads a UNION of active album and track role edges in one query, deduplicating contributor/album/role. `ContributorBrowseSummary` derives unique album sets and ordered roles, filters by name/sort name plus role, preserves contributor IDs (no fuzzy merge) and ignores out-of-snapshot references. LibraryStore reload publishes summaries under its existing generation guard using the full active catalogue, independent of browse search. New extracted browser/detail views show initials, counts, role filters and managed cover rows; shell bindings preserve search/role context across album routes. No new detail reader can publish stale albums for a previous contributor. Existing shared-name editing remains unchanged with its scope explanation. Native acceptance is pending.

- R6 timed lyrics: pure `SynchronizedLyrics` parses a conservative basic-LRC subset, sorts and groups simultaneous cues, retains blank boundaries and binary-searches the active cue at the current position. Invalid/unsupported documents return nil so the complete original remains visible. `NowPlayingLyricsModel` caches timelines only after current-generation/track checks and clears them alongside snapshots. Read-only `PlaybackController.lyricsTime` uses selected resolved queue position and `LyricsPlaybackClock` to convert whole-file CUE time into track-relative time; loading/Stop/out-of-segment clocks do not highlight. UI adds Follow Playback, reduced-motion-aware scrolling and Original LRC. Pure/model regressions cover timestamps/offsets/overflow/fallback, backward seek and CUE bounds, cache clearing and stale reads. Native/audio acceptance remains pending.

- R6 manual editor: `LyricsEditorModel` owns a fixed track ID, stable draft UUID, original provenance, dirty/busy state and separate read/write errors. Successful saves replace one local entry without another read; service reload failures retain the same UUID for row retry. In-place edits retain source/provider and set user-edited. UI confirms discard/deletion and blocks mutation/dismissal while busy. Persistence revalidates active target/UUID owner transactionally and propagates lyrics stepping errors. Isolated model and temporary database regressions cover edit/retry/busy/failure/ownership rollback. Native UI acceptance remains pending.

- R6 saved lyrics: `MusicDatabase.track(id:)` reads active track metadata and `LibraryStore.nowPlayingLyrics` combines it with existing stored lyrics without media access or writes. `NowPlayingLyricsModel` clears previous state and guards generation, cancellation and response track identities; the view also checks current track/revision before rendering. Now Playing shows saved text, version selection, neutral instrumental/empty states, retry and captured-track Mac editor access. Controlled reader regressions cover late track/revision results/errors, cancellation/retry/mismatched identities; disposable persistence integration covers metadata, language/kind/source preservation and deleted/missing tracks. Editor refinement and timed highlighting are described above; native acceptance remains pending.

- R6 expanded-player foundation: the mini-player exposes Open Now Playing in both responsive layouts. Its panel reuses the current-track identity map, artwork renderer, transport/progress/secondary controls and extracted Queue content, without another controller or engine. Large artwork and full titles lead; Queue is inline, beside the card at wide widths or stacked below at compact widths. Close/Escape stays outside scrolling content and does not stop playback. Open Album dismisses and uses the existing origin route. Audio Details presents the existing snapshot inspector inside the panel rather than competing with the shell's metadata sheet. Stored lyrics are described above; native modal/layout/audio acceptance remains pending.

- R6 explicit queue selection: `PlaybackQueue.select` changes only currentIndex; PlaybackController validates resolved index/expected identity before persisting and calling its existing beginLoading pipeline. Queue rows remain actionable during loading and are disabled when unresolved or cache maintenance is active. Restoration tolerates duplicate resolved IDs while preserving queue positions. An internal isolated composition injects preferences/preparation and disables remote/Now Playing integration and preloading for tests; normal app defaults/loader behavior remain unchanged. Domain/controller regressions cover order/preferences, duplicate positions, persisted selection/no autoplay, invalid/stale/unresolved requests, late progress/errors, retry and Stop. Native audio/CUE/DSF acceptance remains pending.

- R6 current-track identity: `MusicDatabase.playbackAlbumIDs` maps queue identities to active albums in bind-limited batches, without media access or revision changes; LibraryStore exposes it and the player reuses full-catalogue artist/artwork caches. Queue/revision request keys and cancellation checks prevent stale identity publication; artwork renders only its loaded path and rejects cancelled reads. Cover/title opens the album within a retained origin, now including Playlists/Locations. Unknown/deleted targets are non-navigable. Temporary regressions cover more than one bind batch, duplicate/missing IDs, delete/restore, credited artist, absent artwork and filtered-out albums. Native acceptance remains pending.

- R6 responsive mini-player foundation: fitting wide/compact layouts retain transport, seek and DSF progress; compact secondary controls use a popover. The Queue popover observes the existing PlaybackController order/index and uses identity-keyed resolved titles, including duplicates/unavailable entries. Opening the popover does not resolve files, replace the queue or start playback; explicit row selection is described above. Pure regressions cover shuffled ordering, duplicate/missing IDs and empty state. Native visual acceptance and remaining R6 expanded-player work are pending; see HANDOFF.md.

- Album Detail player clearance: 32-point bottom safe-area padding separates the scrolling viewport from the fixed mini-player, including digital-only pages ending with tracks. Existing content padding and scroll behaviour remain; no persistence, import, or playback changes. User visual acceptance is pending; validation is recorded in HANDOFF.md.

- Real-shell navigation acceptance fixture: DEBUG-only `LibraryStore.makeNavigationFixture()` creates a temporary synthetic catalogue and uses the existing isolated composition/start gate, with no roots/assets or background destinations. Its regression verifies startup retains the fixture and revision. `Scripts/run-navigation-fixture.sh` always builds/resolves current Debug before launching a separately identified app. Native Back/sidebar/search and compact/wide checks plus remaining limitations are recorded in HANDOFF.md. Settings cache status now loads only for Playback; no-op shell Add Album buttons are removed from Contributors/Settings. No schema/source-media changes.

- Fixture launch routing fails closed: `LibraryLaunchMode` recognizes the navigation/browse fixture bundle identifiers even when tools reopen the app without arguments. Release refuses fixture IDs/flags instead of entering the normal workspace. Cross-configuration tests preserve production routing. This fixes the argument-free UI-reader relaunch incident recorded in HANDOFF.md; it does not audit that earlier live-startup event.

- R3 origin-aware album routes: the Mac shell keeps its selected sidebar destination and stable contributor/box IDs when opening linked albums. Contributor, box-set, and Settings origins use the retained workspace with disabled hidden controls; Back clears only the selected album. Box members now have album links, and their editing toolbar is removed during album presentation. Sidebar transitions clear album selection; removed albums show a recoverable unavailable state. Album views are keyed by album ID and resolve against the full active catalogue. This is presentation-only, with no schema or source-media changes. Native origin-route acceptance remains pending; see HANDOFF.md.

- R3 retained browser presentation: `RetainedBrowseWorkspace` preserves grid/List view identity while showing album detail within Albums. Hidden album/empty-state/filter-clear controls are disabled and excluded from pointer/accessibility interaction; outer search remains usable and returns to results when changed. A debug-only 240-album fixture exercises the production browser/container with synthetic navigation and search. There is no offset schema, database mutation, or source-media change. Cross-destination and relaunch restoration are not implemented by this container. See HANDOFF.md for exact validation and the stale-debug-binary launch incident.

- R3 results-only search: `LibraryStore.search` queries the existing database album-search API without loading other catalogue sections or scheduling background services. Empty queries use cached active albums. Catalogue reload and search have independent generation guards; reload re-applies the latest query after publishing its batched state. Isolated store fixtures disable live startup and background publication/backup resolution. Controlled async regressions cover overlapping refreshes, stale results/errors, and cancellation. No schema, search-index, or source-media change.

- R3 catalogue browse summaries (1 October 2026): two batched persistence queries return ordered album-artist display names, digital ownership, distinct-track availability, and registered-root IDs for active albums. Reading summaries never probes media or increments revision. Physical-only track lists retain digital `none`; unavailable roots override stored asset eligibility. The Mac browser filters ownership, playable/unavailable state, and sources independently. This Mac uses session-only measured `volumeIsLocal` values from available, authorized roots during access refresh, never publication scope or path heuristics. Changed root identities invalidate the cache; unavailable/unmeasured roots remain selectable by name. No schema/snapshot changes or per-card media checks are introduced. Native fixture mode bypasses live catalogue startup. Exact validation is recorded in HANDOFF.md.

- Swift package structure with macOS SwiftUI executable and separate Domain, Persistence, Application, and UI modules.
- Domain identifiers, album/edition model, physical locations, box sets, contributor roles, and derived digital-availability logic.
- SQLite schema migrations 1 through 16, foreign keys, catalogue revision tracking, and core repositories.
- Persistent Mac catalogue stored in the user's Application Support directory.
- Catalogue UI: browse/search albums; browse contributors; add albums; create/rename/move/delete hierarchical locations; create box sets; show basic album details.
- Atomic album creation inside a box set, including inherited physical-location behaviour.
- Album editing plus box-member browse, confirmed move, removal with a standalone placement, and reorder workflows.
- Schema migration 2 adds `physical_location_unknown`, removing ambiguity between a boxed album and a standalone CD whose location is unknown.
- One hundred and two automated tests across nine test suites, last verified with a rebuilt debug `swift test` run on 22 September 2026; the release baseline remains required for packaged delivery.
- Catalogue-content foundation complete: ordered discs/tracks, aliases, contributor roles at album and track level, selected album artwork with local-path provenance, and safe track/alias removal. Album detail supports manual creation of each of these relationships and user-selected front artwork without modifying source files. Legacy path-only album artwork can be explicitly copied into managed storage from Album Detail; the source remains untouched and the catalogue row changes only after a successful copy.
- Storage-root foundation complete: migration 3, persisted root records, security-scoped bookmark creation/resolution, availability checks, and Settings management. Offline and authorization-required roots are retained rather than removed.
- Import Inbox foundation complete: migration 4, cancellable system-content-type scanning of available authorized roots, persistent batches/candidates/errors, recovery of interrupted scans, and Inbox cancellation/retry UI. Scans never create albums, tracks, or digital assets.
- Metadata proposal/review foundation complete: migration 5, local AVFoundation common-tag/duration extraction, provenance-labelled grouping, and explicit create/attach/dismiss choices. A proposed release can be created as a new edition with one press; approval and catalogue creation are recorded in the same transaction. Review never changes an audio file or contacts an external service unless the user separately starts a lookup.
- Confirmed digital-asset foundation complete: migration 6, explicit idempotent creation of albums/discs/tracks/assets from proposed or legacy-approved proposals, root-relative embedded-tag provenance, and calculated missing/offline/partial Library Health. Library Health also flags active albums with no selected front artwork. No asset is copied, moved, relinked, or deleted.
- Local playback foundation complete: AVFoundation shared-output player, root-authorized/file-verified asset resolution, persisted disc queue, previous/next/repeat/shuffle/volume/pause/stop/seek controls, and a Now Playing surface. Player construction, DSF conversion, and preparation run on a user-initiated serial background loader; the MiniPlayer shows `Now Loading “title”…`, remains responsive, and uses a generation guard so only the latest selection may start. Playback failures leave queue and catalogue records unchanged; failed resume or queue transitions stop safely and present local feedback.
- Playlist/queue refinement complete: ordered playlist persistence and editor surfaces, add-track actions, and normal playback-completion advancement through the resolved local queue.
- Snapshot distribution foundation complete: revisioned sanitized JSON publication with a SHA-256 manifest, canonical revision filenames, conflicting-revision refusal, staged manifest/payload replacement, a verified read-only cache updater, and corrupt-download fallback to the prior cache.
- Device-local SMB mapping foundation complete: persisted published-root to local-URL mappings are independent of the replaceable snapshot; selected folders are retained as security-scoped bookmarks.
- Portable iPad SwiftUI shell complete: `MusicLibraryPadShell` displays read-only cache status and local SMB mappings, offers system folder selection and manual verified refresh with non-blocking fallback messaging. It is a Swift package library, not yet a separately packaged iPad application.
- Read-only iPad browsing complete: the published JSON payload now contains stable album identity, edition/year/catalogue metadata, and CD/digital flags. The cached payload is checksum-verified again before decoding; the shell provides Unicode search plus album list/detail presentation, without edit controls.
- Companion track payload and SMB resolution complete: the sanitized payload contains ordered discs/tracks and root-relative asset references only. The client resolves an available asset solely against a matching device-local mapping, rejecting absolute/traversal paths and reporting unmapped or unavailable assets without guessing a URL.
- Read-only iPad playback foundation complete: `CompanionPlaybackController` accepts only a resolved mapped URL, checks that it exists, then uses local `AVAudioPlayer` playback. Failed opens and non-playable assets show local feedback and leave all catalogue/snapshot/mapping data unchanged.
- iPad application composition and launch-time refresh indication complete: `MusicLibraryPad` is a SwiftUI executable target that locates all companion state in Application Support. The client compares source/local manifest modification dates only to expose a refresh indicator; it never replaces cache content until an explicit verified refresh.
- iPad lifecycle/deployment preparation complete: the companion repeats the source-date check on scene activation, and `project.yml` reproducibly generates `MusicLibraryPad.xcodeproj` with automatic signing configuration. The Xcode project builds the shared iPad modules directly to avoid local package-resolution cache failures; an unsigned iOS Simulator build succeeded on 22 July 2026. Select a Development Team for device deployment.
- Device-local iPad favourites, recent-play history, and play counts complete: `CompanionPreferenceStore` persists starred published album IDs, the newest 20 locally played album IDs, and local album playback-start counts alongside companion state. Album detail can add/remove a favourite, the album list displays stars and local counts, filters favourites, and shows Recently Played after a local playback start. Snapshot refreshes do not alter those preferences. They never enter the snapshot or Mac catalogue.
- Device-local iPad resume foundation complete: the companion stores a paused or switched-away track's elapsed seconds by published track ID, then supplies it only when that same mapped track is played again. Resume data is independent of the snapshot and Mac catalogue, and positions within three seconds of a track end are ignored so completed tracks restart normally.
- Mac publication integration complete: Settings chooses a security-scoped destination, supports explicit publish, shows a status string, waits five seconds after the final change before automatic publication, and retains the current revision plus three prior revision payloads after manifest-last publication.
- Mac publication observability complete: the store tracks observed catalogue and last-published revisions, schedules after an observed revision change, and attempts a best-effort scene-background publish without treating it as a hard quit blocker.
- Mac publication pending-state handling complete: Settings shows pending work and automatic/background publication skips a revision already known to be published.
- Master backup and restore workflow complete: Settings stores dated standalone master database backups plus SHA-256 manifests in the selected NAS destination's `MasterBackups` folder, retains seven daily and twelve monthly restore points, makes one automatic backup on a changed-catalogue day, and restores only after verification while retaining the replaced live master in the local Recovery folder. Restore and retention reject non-canonical or traversal manifest filenames before opening or deleting any path.
- Catalogue-only correction UI complete: the Mac album editor corrects album title/edition fields; Album Detail now edits track titles and shows track credits; contributor-name editing updates the shared catalogue contributor record and clearly states that source audio tags are not changed.
- Manual external metadata lookup foundation complete: an Import Inbox proposal can explicitly open a MusicBrainz text-only search. The user must press Search before any request is sent; the provider has an identifying User-Agent and a one-request-per-second gate. Results are ephemeral previews with no accept/apply action, no catalogue writes, and no audio upload.
- Release proposal review rows show imported folder artwork, title/artist/provenance metadata, and the state-appropriate actions in separate left, middle, and trailing columns. Artwork is presentation-only until the existing explicit review/approval flow is completed.
- Reviewable external metadata selection complete: a MusicBrainz result can be saved against an import proposal, then title, artist, and disc-count differences can be accepted independently. Applying selections updates only the pending import proposal with provenance; later catalogue creation remains separately approved.
- Manual lookup reliability complete: identical title/artist requests reuse a session-only in-memory MusicBrainz response cache, while temporary HTTP 429/5xx and URL-loading failures use up to two bounded retries. No retry is scheduled unless the user already initiated the lookup.
- Extended MusicBrainz field review complete: country/region and catalogue number are independently selectable, persisted in schema 9, and transferred into the resulting album only through the existing explicit proposal approval and creation workflow.
- Physical-album MusicBrainz prefill complete: the Mac **Add Physical Album** form offers an explicit text-only search, release-detail review, cover/track-list preview, and **Use Selected Release** action. The selected release can fill title, release year, country/region, label, catalogue number, barcode, media format, disc count, and the primary artist contributor. Its front cover can be explicitly saved into managed artwork storage when the physical album is submitted; the album and selected cover row are created atomically. Placement, notes, and additional contributor rows remain user-controlled; no catalogue row is created until the form is submitted, and source audio is never uploaded or modified.
- Broad catalogue search complete: album search now matches title, edition, catalogue number, barcode, aliases, track titles, album/track contributors, box-set titles, direct physical locations, and inherited box locations. The existing FTS5 table is populated transactionally on migration and after successful revisions, using normalized phrase-prefix terms; the legacy LIKE predicates remain as a compatibility fallback.
- Physical-location management complete: the Mac renders parent-linked locations as full paths, supports moving nodes with self/descendant cycle prevention, and guards deletion when children, albums, or box sets still reference a node. Editors and pickers display the same full hierarchy paths.
- Recently Deleted recovery complete for albums, playlists, and empty box sets: Albums can be moved to Recently Deleted from their context menu, and Settings lists deleted albums, playlists, and empty box sets with restore actions. Playlist recovery retains its ordered items. A box set must be empty before deletion, preventing invalid inherited physical placement. Recovery never changes media files.
- JSON export UI complete: Settings opens a standard macOS Save dialog to export the current catalogue's portable JSON representation. Export does not copy audio or alter catalogue data.
- CSV export complete: Settings can export album-level catalogue data as quoted CSV for spreadsheet use, including edition, release, country, catalogue, and availability fields.
- Catalogue maintenance complete: Settings previews and optionally removes only superseded terminal scan batches, contributors with no album/track credit, and physical-location nodes not used by an album, box set, or used descendant. One catalogue revision is recorded only when rows are removed, and a complete local recovery archive is created before cleanup.
- Complete catalogue archive/restore complete: a user-selected `.musiclibraryarchive` folder contains a consistent SQLite online backup, every app-managed artwork file, and a manifest with byte counts and SHA-256 checksums. Restore verifies the complete package and SQLite integrity before replacing the live catalogue, keeps a local pre-restore archive, remaps recorded managed-artwork paths, and rolls back the live database/artwork if installation fails. Source audio and tag-write backups are never included or modified.
- Explicit catalogue reset complete: the user must type `RESET`; the app first creates a complete local recovery archive, then clears catalogue/import data and managed artwork while retaining registered local/NAS storage roots. It never deletes or changes source audio.
- Album rating/favourite UI complete: add/edit forms expose the agreed shared 1–5 rating and favourite marker, album detail displays the saved values, and the published read-only album payload carries the rating.
- Field-level catalogue activity history complete: every successful revision increment records a transactional Mac-originated revision marker. Album edits, track edits, artwork add/migrate operations, playlist lifecycle/name edits, playlist membership/reordering, and album-alias add/remove operations also record one `edit_event` row per changed field with old/new values. Settings shows the latest marker and field diffs. The existing schema version 16 and snapshot contract are unchanged; marker and field rows share a strictly increasing millisecond timestamp so rapid edits remain associated with the correct revision. This is audit history only, not undo/replay.
- Import attention routing complete: Settings lists failed, cancelled, or error-containing import batches and routes **Review Import** directly to the selected Import Inbox batch. It does not retry or alter a scan automatically.
- Folder-scope foundation complete: every registered music folder is explicitly **This Mac only** or **NAS / iPad music**. The Mac Album list filters All Music, NAS / iPad Music, or This Mac Only; an album with assets under both roots appears in both source views. Published snapshots include only NAS / iPad albums and assets, so a local-only recording is never offered to the companion. Settings exposes an explicit per-folder scope picker and Rescan action. The Library Changes list intentionally shows only the most recent scan for each registered folder while retaining earlier batches internally for audit/debugging.
- Safe rescan reconciliation complete: after an explicit completed scan of an available registered folder, schema 16 compares the discovered root-relative paths with existing asset references for that root and records a review list of missing files. A user must explicitly confirm each result before its catalogue asset is marked `missing`. Confirmation retains the track and all catalogue history and never deletes, moves, or modifies source media. An offline or unavailable root is never reconciled and is therefore never interpreted as deleted.
- Child-folder import complete: Library Changes can scan a user-selected album folder only when it is inside a registered available music folder. Candidate asset paths are prefixed back to the registered root, so later playback, health checks, and snapshots keep one stable identity model. A child scan intentionally does not perform missing-file reconciliation; only a full registered-root rescan is allowed to make absence claims. Retrying a child batch preserves its original folder scope.
- Reviewed missing-reference cleanup complete: each rescan review offers two explicit outcomes. **Mark missing** retains the `digital_asset` and sets its availability to `missing`; **Remove asset reference** permanently removes only that missing `digital_asset` record. The latter is available only from the review produced by a completed available-root rescan. Neither choice deletes or changes source media, tracks, albums, contributors, or playlist entries.
- Manual replacement-file relink proposals complete: a missing-file review can open the system file picker for a replacement audio file. The chosen file must be a readable regular audio/DSF file inside that asset's existing available registered root. The app derives the root-relative path and stores a deduplicated proposal only; it does not move, rename, copy, or retag media, and it does not change the active catalogue path until the user explicitly applies the proposal from Settings.
- Rescan attention filtering complete: Library Changes separates **New audio files** (scanned root-relative paths not already represented by a digital asset in that root) from an expandable complete scan diagnostic list. Embedded metadata extraction and release proposals run only for those new paths, so an ordinary health rescan cannot repeatedly propose catalogue albums that already exist. The scanner reports transient recursive-walk progress (items examined, audio candidates found, current relative path); Library Changes displays retained file-level errors and an explicit completed outcome without treating any scan result as an automatic catalogue mutation.
- Combined rescan and metadata review complete: Library Changes keeps the fast reconciliation-only **Retry Scan** and the explicit metadata-only action, and additionally offers **Rescan and Read Metadata for New Files**. The combined action selects the new audit batch immediately, waits for a successful completed scan, then runs the same unregistered-path-only metadata extraction once. Failed/cancelled scans are never analyzed, and a scan with no new paths produces no proposals. Ordinary Rescan semantics remain unchanged.
- Existing-edition digital attachment complete: a proposed release offers **Create New Edition**, **Attach to Existing Edition**, and **Dismiss** without a preliminary approval click; legacy approved rows remain supported. Creation or attachment records approval and the chosen catalogue result in one atomic transaction. Attachment first builds a read-only file-to-track preview. A populated target must match the proposal's complete disc-number set and exact per-disc track counts; the ordered scanned files are then paired with ordered catalogue tracks without replacing catalogue metadata. An empty target receives the proposal's disc/track structure but retains its existing album/edition fields. The write transaction revalidates proposal status, target shape, and root-relative path uniqueness; a mismatch or reused path rolls back without a revision. Repeating the same successful attachment is idempotent, and source audio is never copied, moved, renamed, retagged, or deleted.
- Library Changes refresh and metadata grouping correction complete: retry selects its new audit batch immediately and the detail reloads as that batch's recorded state changes. Proposal identity normalizes Unicode composition, collapses harmless whitespace, and ignores letter case only for grouping; one divergent `ARTIST` without `ALBUMARTIST` may join a clear multi-track majority only within the same album folder. The first source spelling remains visible for review. Distinct registered roots remain separate scans and are never automatically merged.
- Track rating UI complete: schema 10 stores the same optional 1–5 scale on tracks; the Mac add/edit-track sheets set it, album detail displays it, and published read-only track data includes it.
- Detailed track-editor UI complete: the Mac editor corrects a track's title, display position, duration, work, movement number/name, and instrumental flag. These are catalogue-only corrections and never modify source audio tags.
- Contributor-credit maintenance complete: album and track credits have explicit destructive controls plus a catalogue-only credited-name/role editor. Removing a credit preserves the shared contributor record and other credits; editing the displayed name or role does not alter the shared person or source audio files. A role change appends the credit to the selected role's ordered list.
- Disc management complete: album detail supports moving a disc earlier/later and an explicit confirmation before removing a disc and its catalogue tracks. Reordering is SQLite-unique-safe; deleting a disc cannot bypass protected digital assets and never changes source files.
- Mac playback integration complete: standard macOS media keys/Now Playing controls are registered for play, pause, previous, and next; the playback bar displays the source container plus decoded runtime sample rate and channel count. Original bit depth and actual DAC output format remain real-hardware verification items rather than values the app guesses.
- Read-only snapshot compatibility gate complete: the client rejects a verified-but-newer unsupported catalogue schema and keeps its prior verified cache. The maximum currently supported published schema is 10.

Not yet implemented or deliberately deferred:

- General deletion/recovery beyond albums, playlists, and empty box sets; source-tag formats beyond FLAC; any internet lyrics provider; AI modules; live NAS endurance/latency validation; and final iPad device validation. FLAC write-back and manual plain/LRC lyrics are implemented.

Remaining general recovery should be designed specifically for box sets before implementation, because hiding a box set without changing or hiding its member albums would violate the physical-placement model. Keep source media untouched; preserve identity and ordering invariants; and require explicit user action. A Mac recheck refreshes the derived availability of reachable root-relative files without changing paths or catalogue revision. A reviewed individual relink can be explicitly applied as a catalogue-only path update; it must never move or rename media. Playlists support create, ordered membership, rename, soft delete, item removal, reordering, and playback. Do not allow companion clients to alter the catalogue.

## 1. Fixed decisions

These decisions are requirements unless the user explicitly changes them:

1. macOS is the only platform allowed to create or modify catalogue data.
2. The authoritative live SQLite database is stored locally on the Mac, never opened directly from the NAS.
3. The Mac publishes consistent, versioned database snapshots to the NAS.
4. iPad and Android download snapshots into their own local storage and open them read-only.
5. One album profile represents one specific edition or pressing.
6. The same album profile represents both its physical CD and digital files.
7. `hasCD` and physical location are album-level data; there is no physical-copy table in version 1.
8. Digital availability is derived from track/file records rather than stored as a Boolean.
9. Different editions are separate album profiles, distinguished by a user-editable edition label and structured release fields.
10. A multi-disc album is one album with several discs. A box set groups several independently named album profiles.
11. Albums in a box inherit the box's physical location.
12. Scanning and online matching never rewrite source audio files automatically.
13. Online metadata is proposed and reviewed before becoming catalogue metadata.
14. Import review is persistent and resumable.
15. Media files remain in user folders or on the NAS; the app does not create a hidden duplicate library.
16. AI providers are optional adapters and must not be dependencies of the catalogue, scanner, or player.
17. iPad is the first companion client; Android is deferred.
18. CD ripping is out of scope. The app imports existing audio files only.
19. Read-only clients access NAS audio through SMB using device-local user-selected root mappings.
20. Snapshot publication supports manual publication and automatic publication five seconds after the final debounced successful change and on orderly Mac app quit. Retain the current published snapshot plus three prior revisions.
21. Catalogue metadata is editable on the Mac even when embedded rip tags are wrong. Corrected album titles, track titles, and contributor names are stored in the catalogue first; the original audio files are never rewritten in the initial release.
22. File tag write-back is a later opt-in feature. It must show a per-file/per-field preview and offer a recoverable backup before modifying any source file.
23. Read-only companion clients may store device-local favourites, recent plays, play counts, and resume positions. These preferences are explicitly local to that device, never alter the published catalogue, and do not sync to the Mac or other clients in version 1. Shared playlists remain Mac-catalogue data and therefore read-only on companion clients.
24. A physical-CD album may deliberately have an unknown physical location. Model this as an explicit `locationUnknown` state, not a blank location reference: a blank/absent physical location is otherwise ambiguous with a digital-only album or unfinished data. The UI shows “Unknown location” and permits assigning a location later.
25. Curated catalogue ratings use one shared 1–5 star scale for albums and tracks. Album-rating UI is delivered first; track ratings use the same scale when added. Ratings are Mac-authored catalogue data and are published read-only to companions, distinct from device-local favourites and play history.
26. Published snapshots are for read-only companion distribution and companion rollback only; they are not the primary backup of the live Mac catalogue. The Mac must later provide explicit, verified, dated master SQLite backups to the NAS and restore from those backups. Create a backup before risky operations (especially future tag write-back), and once daily only when the catalogue has changed. Retain 7 daily and 12 monthly master backups. A restore verifies checksum and SQLite integrity, preserves the current master as a recovery copy, then replaces/reopens the master. Published-snapshot import may be considered only as a separate emergency reconstruction feature.
27. External metadata lookup is manually triggered in version 1; importing/scanning never contacts a network provider automatically. Every external result is presented as a preview/proposal, and no proposed value changes the catalogue until the user explicitly accepts it.
28. User-selected artwork is copied into managed catalogue storage rather than referenced only by its original path. Managed artwork is included in complete catalogue archives and later companion publication; the scheduled SQLite-only master backup remains a lighter database recovery point. Existing legacy local-path records may be migrated explicitly: verify the readable source, copy into the managed directory, update the same artwork row transactionally, and remove the newly copied file if the database update fails. Never modify or delete the original source, and leave the row unchanged when the source is unavailable.
29. Internet metadata lookup uses textual catalogue/tag identifiers only when the user explicitly initiates it. Scanning never makes automatic network requests. Source audio files are never uploaded by default. Future acoustic fingerprint lookup is disabled by default and must require a clearly labelled user action and approval before a derived fingerprint is sent to a provider.
30. Routine catalogue cleanup is preview-first and narrow: remove only superseded terminal import batches, truly uncredited contributors, and unreferenced physical locations. It must create a verified complete local recovery archive first and must not remove albums, tracks, playlists, active credits/locations, registered roots, managed artwork in use, or source media.
31. Full catalogue reset is a separate typed-confirmation operation. It preserves registered storage roots, creates a complete local recovery archive first, and never touches source media. Complete archive restore verifies every declared payload before closing the live database and preserves a rollback copy until the restored database and artwork reopen successfully.

## 2. Terminology

- **Album:** one catalogued edition/pressing, not an abstract release group.
- **Disc:** an ordered medium within one album.
- **Track:** a position on a disc and its catalogue metadata.
- **Digital asset:** one concrete audio file associated with a track.
- **Storage root:** a folder selected by the user, such as a local Music folder or mounted NAS share.
- **Storage-root scope:** `localOnly` means playable on the Mac but absent from companion snapshots; `nasPublished` means included in companion snapshots. It is a user-editable folder property, not inferred from an individual album title or path.
- **Box set:** a physical container grouping multiple album profiles.
- **Candidate:** a not-yet-confirmed album assembled from files, barcode/photo input, or online search.
- **Proposal:** metadata from an external source presented for comparison.
- **Snapshot:** a consistent copy of the Mac catalogue published for read-only clients.

Use these names consistently in code, UI copy, tests, and documentation.

## 3. Module boundaries

Create separate Swift packages or targets with one-way dependencies:

```text
MusicDomain              Pure value types, identifiers, enums, validation
    ↑
MusicPersistence         SQLite schema, migrations, repositories, transactions
    ↑
MusicMetadata            Embedded-tag readers, MusicBrainz, artwork, fingerprinting
MusicFileScanning        Roots, enumeration, grouping, file identity, relinking
MusicPlayback            Queue and AVAudioEngine implementation
MusicSnapshot            Publish/download manifest and verification logic
    ↑
MusicApplication         Use cases coordinating repositories and services
    ↑
MusicUIComponents        Reusable SwiftUI components
    ↑
MusicLibraryMac          macOS composition root and platform integrations
MusicLibraryPad          Read-only iPad composition root, later
```

Rules:

- `MusicDomain` must not import SwiftUI, GRDB, AVFoundation, or networking frameworks.
- UI views must not execute SQL or call provider endpoints directly.
- External providers conform to protocols defined by the application/domain boundary.
- The playback module receives resolved local URLs; it does not query catalogue tables.
- Every write use case runs through a transaction in the Mac application.
- Read-only clients compile without write-use-case UI and open SQLite using read-only flags.

## 4. Identifier and time conventions

- Use UUID strings generated by the app for all internal primary keys.
- Store UUIDs in canonical lowercase textual form for portability across Swift and Android.
- Use external IDs only as alternate identifiers; never use a MusicBrainz ID as an internal primary key.
- Store timestamps as UTC ISO-8601 strings with fractional seconds, or consistently as Unix milliseconds. Choose once in migration 1 and do not mix formats.
- Store durations as integer milliseconds.
- Store file sizes as 64-bit integers.
- Store disc and track positions as integers; preserve an optional display position for unusual releases.
- Store user-facing text as Unicode without destructive normalization. Maintain normalized search columns or an FTS index separately.

## 5. Database schema version 1

The names below are normative. Exact SQL may change to accommodate GRDB, but relationships and delete behaviour should remain.

### `album`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | Internal UUID |
| `title` | TEXT NOT NULL | Edition title |
| `sort_title` | TEXT | Optional user override |
| `edition_label` | TEXT | e.g. `Japan version`, `2011 remaster` |
| `release_date` | TEXT | Partial dates need separate precision or text handling |
| `release_year` | INTEGER | Search/sort convenience |
| `country_code` | TEXT | Prefer ISO code when known |
| `label_name` | TEXT | Version 1 may keep label denormalized |
| `catalogue_number` | TEXT | Preserve punctuation and leading zeroes |
| `barcode` | TEXT | Text, never numeric |
| `remaster_year` | INTEGER | Nullable |
| `media_format` | TEXT | CD, SACD, Hybrid SACD, etc. |
| `disc_count` | INTEGER NOT NULL | Minimum 1 |
| `has_cd` | INTEGER NOT NULL | SQLite Boolean |
| `physical_location_id` | TEXT FK nullable | Must be null when album belongs to a box |
| `physical_note` | TEXT | Optional free-text detail |
| `notes` | TEXT | User notes |
| `rating` | INTEGER | Nullable, constrain to agreed scale |
| `is_favourite` | INTEGER NOT NULL DEFAULT 0 | |
| `created_at` | timestamp | |
| `updated_at` | timestamp | Updated by write transaction |
| `deleted_at` | timestamp nullable | Recently Deleted tombstone |

Do not add a stored `has_digital` column.

### `album_alias`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID |
| `album_id` | TEXT FK | Cascade with album |
| `name` | TEXT NOT NULL | Alternate title |
| `locale` | TEXT | e.g. `zh-Hant`, `ja`, `en` |
| `kind` | TEXT | original, translated, romanized, alternate |

### `physical_location`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID |
| `parent_id` | TEXT FK nullable | Self-reference, restrict deletion when used |
| `name` | TEXT NOT NULL | e.g. `Shelf 2` |
| `sort_order` | INTEGER | Sibling order |
| `notes` | TEXT | |

Reject cycles in the application layer. Build the display path from ancestors and cap traversal depth defensively.

### `box_set`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID |
| `title` | TEXT NOT NULL | |
| `edition_label` | TEXT | |
| `physical_location_id` | TEXT FK NOT NULL | One inherited location |
| `notes` | TEXT | |
| `created_at` | timestamp | |
| `updated_at` | timestamp | |
| `deleted_at` | timestamp nullable | |

### `box_set_album`

| Column | Type | Notes |
|---|---|---|
| `box_set_id` | TEXT FK | Composite PK, cascade with box |
| `album_id` | TEXT FK UNIQUE | An album belongs to at most one box |
| `position` | INTEGER NOT NULL | Unique within box |

Adding an album to a box must set `album.has_cd = true` and clear `album.physical_location_id` in the same transaction.

### `disc`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID |
| `album_id` | TEXT FK | Cascade with album |
| `number` | INTEGER NOT NULL | Unique within album |
| `title` | TEXT | Optional disc subtitle |
| `media_format` | TEXT | Optional override |

### `track`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID |
| `disc_id` | TEXT FK | Cascade with disc |
| `number` | INTEGER NOT NULL | Unique within disc |
| `display_position` | TEXT | Optional A1/B2 or unusual numbering |
| `title` | TEXT NOT NULL | |
| `sort_title` | TEXT | |
| `duration_ms` | INTEGER | Canonical catalogue duration |
| `work_name` | TEXT | Classical work |
| `movement_number` | INTEGER | |
| `movement_name` | TEXT | |
| `is_instrumental` | INTEGER | Nullable if unknown |
| `notes` | TEXT | |

Do not store a single artist string as the only contributor representation.

### `contributor` and role joins

`contributor` contains `id`, `name`, `sort_name`, optional locale, notes, and timestamps.

Use `album_contributor` and `track_contributor` join tables containing the parent ID, contributor ID, role, credited name, and position. Roles include album artist, performer, composer, conductor, orchestra, ensemble, soloist, featured artist, remixer, and producer. Role is data, not a hard-coded one-to-one column.

### `storage_root`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID |
| `display_name` | TEXT NOT NULL | |
| `last_known_path` | TEXT NOT NULL | Diagnostic/UI use |
| `bookmark_data` | BLOB | macOS security-scoped bookmark; absent on clients |
| `volume_identifier` | TEXT | When available |
| `status` | TEXT | online, offline, permissionRequired |
| `last_seen_at` | timestamp | |

Read-only clients may have a separate device-local SMB root mapping because a Mac path is not meaningful on iPad. Device-local mappings must not modify the published catalogue snapshot. The iPad must request SMB access through its own system file picker and map the selected root to a published root ID.

### `digital_asset`

| Column | Type | Notes |
|---|---|---|
| `id` | TEXT PK | UUID |
| `track_id` | TEXT FK | Restrict track deletion unless asset handled |
| `storage_root_id` | TEXT FK | |
| `relative_path` | TEXT NOT NULL | Normalize separators in catalogue representation |
| `file_resource_id` | TEXT | Platform identifier when stable |
| `file_size` | INTEGER NOT NULL | |
| `modified_at` | timestamp | Filesystem timestamp, not catalogue edit time |
| `duration_ms` | INTEGER | Measured file duration |
| `codec` | TEXT | flac, alac, pcm, aac, mp3, etc. |
| `container` | TEXT | flac, m4a, wav, aiff, etc. |
| `sample_rate_hz` | INTEGER | |
| `bit_depth` | INTEGER | Nullable when not meaningful |
| `channel_count` | INTEGER | |
| `bit_rate` | INTEGER | Nullable |
| `origin` | TEXT | cdRip, download, highResolution, localOther, aiGenerated |
| `content_hash` | TEXT | Full SHA-256, calculated lazily |
| `quick_signature` | TEXT | Fast identity aid |
| `acoustid` | TEXT | External fingerprint result if known |
| `availability` | TEXT | available, rootOffline, missing, permissionRequired, invalid |
| `last_verified_at` | timestamp | |

Allow multiple assets for one track. One may be marked preferred using a separate preference column or table. Never infer duplicates from filename alone.

### Remaining tables

Implement these with UUID primary keys and appropriate foreign keys:

- `external_identifier(owner_type, owner_id, provider, kind, value)` with schema 17 uniqueness on owner/type/provider/kind/value and a provider/kind/value lookup index. Separate albums may share a selected external release; internal UUIDs remain independent. Migration preserves existing identifiers and does not change the catalogue revision.
- `artwork(owner_type, owner_id, role, local_path, remote_url, mime_type, width, height, source, is_selected, checksum)`.
- `lyrics(track_id, language, kind, text, source, provider_id, is_user_edited)` where kind is plain or synchronized.
- `playlist(id, name, notes, created_at, updated_at, deleted_at)`.
- `playlist_item(id, playlist_id, track_id, preferred_asset_id, position)`; membership survives asset outages.
- `import_batch(id, kind, status, source_description, started_at, completed_at, scan_cursor, error_summary)`.
- `import_candidate(id, batch_id, status, proposed_payload, selected_provider_id, confidence, error_message, created_album_id)`.
- `edit_event(id, entity_type, entity_id, field_name, old_value, new_value, source, occurred_at)`.
- `catalogue_state(singleton_id, schema_version, catalogue_revision, last_published_revision, last_published_at)`.

Use an FTS5 index for album titles, aliases, edition labels, track titles, contributor names, catalogue numbers, barcodes, box names, and location path text. The current implementation rebuilds this index transactionally after migration and each successful catalogue revision, which favors correctness and straightforward recovery. If catalogue size later makes full rebuilds expensive, replace it with incremental triggers or a batched update without changing the indexed fields or query semantics.

`edit_event` is also the Mac audit stream. A `catalogue/catalogue_revision` row is the marker for each committed revision; related album, track, artwork, playlist, playlist-item, and album-alias rows use the same `occurred_at` value and store field-level old/new text. `MusicDatabase` makes marker timestamps strictly increasing to avoid ambiguity when consecutive writes occur within one wall-clock millisecond. The read-only snapshot remains unchanged because this history is local audit data rather than published catalogue content.

### Managed artwork migration

Artwork selected from a file picker is copied into the application-managed
`Application Support/MusicLibrary/Artwork` directory. Older catalogue rows may
still contain a path into a user music folder. Album Detail exposes an explicit
per-artwork migration action for those rows only; a path already inside managed
storage is treated as portable and is not copied again.

The migration is deliberately copy-first and catalogue-only:

1. Resolve and trim the stored legacy path, and require that the source is still
   present and readable.
2. Copy the source into managed storage using the artwork store's unique-name
   policy. Do not rename, move, rewrite, or delete the source.
3. In one SQLite transaction, update the existing artwork row's `local_path`
   and provenance `source`, preserving its ID, role, and `is_selected` state,
   and increment the catalogue revision once.
4. If the transaction fails, remove only the newly copied managed file and leave
   the original artwork row unchanged. A missing source produces a user-visible
   error and no database or filesystem mutation.

## 6. Domain invariants

Enforce these in application validation and, where possible, database constraints:

1. An album belongs to zero or one box set.
2. A boxed album has `has_cd = true` and no direct `physical_location_id`.
3. A standalone album with `has_cd = true` should have a physical location or be explicitly marked `location unknown`.
4. Setting `has_cd = false` clears its standalone location and removes box membership only after confirmation.
5. A box set must have a physical location.
6. Box positions and disc/track numbers are unique within their parent.
7. A digital asset belongs to exactly one track in version 1.
8. Removing the last usable asset changes derived digital status; it does not alter `has_cd`.
9. Soft-deleted records do not appear in normal search, boxes, or playlists, but relationships needed for restoration remain.
10. Permanent deletion is blocked when restoration-dependent relationships have not been handled.
11. Confirming an import candidate is idempotent; retrying after interruption must not create another album.
12. Every confirmed external value retains provider provenance.
13. A catalogue write increments `catalogue_revision` once per committed user operation, not once per SQL statement.
14. Publishing never changes catalogue content or revision.

## 7. Derived digital status

Calculate album status using all non-deleted expected tracks and their preferred assets:

```text
none:
    no track has a digital asset

complete:
    every expected track has at least one available playable asset

partial:
    at least one, but not every, expected track has an asset

offline:
    every expected track has an asset reference, but one or more roots are offline
    and no asset is known to be individually missing

broken:
    one or more referenced assets are confirmed missing, invalid, or unreadable
```

Precedence when several conditions apply: `broken` > `partial` > `offline` > `complete` > `none`. Keep the detailed counts so UI can say `9 of 10 tracks available` rather than only showing a state.

Do not mark every file missing when a NAS root is disconnected. First determine root availability; mark assets `rootOffline` and preserve their paths.

## 8. Add Album use case

The Mac Albums toolbar exposes one **Add Physical Album** command for releases that exist only in the physical collection. The form captures structured edition fields (including label, catalogue number, barcode, remaster year, and media format), one or more contributor credits with roles, rating/favourite state, physical and catalogue notes, and an explicit placement choice: a structured location, an existing box set, or unknown for now. A new location can be created and selected without leaving the form. Exact contributor names already in the catalogue are reused case-insensitively. The album, any newly needed contributor rows, all album-role joins, optional box membership, selected release reference, optional structured discs/tracks, and an explicitly selected MusicBrainz front cover are written in one transaction with one catalogue revision; invalid credit, placement, track-list or artwork-path data leaves no partial album. No digital assets are created, even when a track listing is included: derived digital availability is `none` and the album is not offered to the player until audio is attached later. Artwork from a local file plus manual disc/track detail can still be added from Album Detail after creation.

Physical entry uses one resizable workspace: Find → Review → Your Copy → Save. Find offers user-triggered MusicBrainz title/artist, barcode, catalogue-number/optional-artist and exact release-URL lookup, or manual entry; Back preserves search and the catalogue draft. URL mode accepts only MusicBrainz release URLs with canonical UUIDs, never release-group/artist/arbitrary origins or credentialed URLs; it extracts the ID and calls the fixed HTTPS API. Barcode strings preserve leading zeros and must contain ASCII digits. Search literals escape quotes/backslashes before URL query encoding. Typed query and detail cache namespaces are distinct; concurrent requests reserve rate-limit slots before suspending. Switching lookup modes cancels/invalidates pending searches and clears old candidates without erasing the per-mode input. Search responses are generation/cancellation guarded, and selected-detail responses are cancellation/selection guarded. Selecting a different release requires confirmation before replacing identity/edition/album-artist/cover fields, including clearing fields absent from the new release and resetting Include track listing to off; location, notes, rating and non-album-artist credits are preserved.

Structured MusicBrainz media retain medium position/title/format, track position/printed number/title/duration, and optional pregap. Missing track title falls back to recording title; unavailable durations remain unknown, not zero. The existing flattened `trackTitles` remains a compatibility preview, never a create input. `ExternalReleasePreview.physicalDiscs` requires medium positions 1…mediaCount (at most 99), each positive declared track count matching every returned track and unique positions 1…trackCount, usable titles and nonnegative known durations. Pregap must have position 0. Unsupported data-track content or undecodable pregap prevents inclusion. Review defaults Include track listing off and explains unavailable detail; when on, disc count is derived and locked. `NewAlbumDisc`/`NewAlbumTrack` cross application/persistence boundaries without provider coupling. Persistence validates count/unique positions and track drafts before inserting within the existing album transaction; no nested public createDisc/createTrack calls or extra revisions. SQL failures roll back all catalogue rows. Track-specific credits/recording IDs remain follow-up scope rather than guessed roles/provenance. Schema remains 17.

Album Detail shows printed track positions where present and counts all catalogue tracks independently of playback readiness. One batched `MusicDatabase.availableTrackIDs(albumID:)` query per detail content refresh supplies available asset/root IDs through LibraryStore. Header and row Play controls require those IDs, so physical-only rows and tracks in mixed albums without a currently available digital asset are not presented as playable. Rendering performs no source-file probe; playback still verifies authorized roots and actual files when explicitly invoked.

Review validates optional years as four ASCII digits in 1000…9999 and rejects invalid nonempty values. Entirely blank default album-artist rows are ignored; a role or credited-name override without a name is incomplete, and at least one named credit is required. Your Copy offers direct location, existing box, or Set location later. Inline Create Location is immediate and explicitly survives cancelling the album. Save disables duplicate submission, preserves failed drafts, and returns the committed album for detail navigation. A refresh failure after commit is reported separately, not as a failed creation inviting duplicate retry. Cancel confirms only meaningful draft changes. The remote-cover checkbox allows an explicit save without cover; failed download leaves the draft available for retry. Local artwork remains available from Album Detail.

Physical-entry Save records the selected MusicBrainz UUID as an album-owned `musicbrainz` / `release` identifier in the same create transaction as credits, placement and selected artwork, even when the cover is disabled. It records a selected release reference, not a claim that locally edited fields are externally verified. Clearing the release selection detaches the reference before Save. Album Detail exposes a trusted release link. Import-proposal creation does not yet persist this association; do not claim all historical/imported albums have IDs.

Duplicate suggestions are read-only and exclude deleted albums. Exact selected release ID takes priority, then normalized barcode plus matching title/recorded album artist, then normalized catalogue number plus matching title/artist. Barcode leading zeros remain significant; title alone never blocks another pressing. Review explains each match. Open Existing requires draft-discard confirmation and creates nothing; Add Separate Edition explicitly acknowledges suggestions before Continue/Save. Changed suggestions invalidate that acknowledgement. No automatic merge, correction or overwrite occurs. Suggestions use cached batched summaries/IDs, not per-row SQL, filesystem probes or network calls. Structured physical track creation remains deferred.

All entry methods create an `AlbumDraft` rather than writing album tables directly.

```swift
struct AlbumDraft {
    var source: DraftSource
    var metadata: AlbumMetadataProposal
    var discs: [DiscDraft]
    var hasCD: Bool
    var physicalPlacement: PhysicalPlacement?
    var matchedExistingAlbumID: AlbumID?
    var externalIdentifiers: [ExternalIdentifier]
    var artworkChoices: [ArtworkCandidate]
}
```

Flow:

1. Capture barcode/photo/search/folder/manual input.
2. Build a local draft immediately.
3. Fetch zero or more external proposals without blocking manual continuation.
4. Show exact edition fields and track-list differences.
5. If a likely existing album is found, require the explicit choice `attachExisting` or `createNewEdition`.
6. Validate physical placement:
   - standalone CD requires a structured location or explicit unknown location;
   - boxed CD requires a box and no album location;
   - digital-only album requires neither.
7. Confirm in one transaction.
8. Record edit/provenance events and mark the import candidate confirmed.
9. Increment the catalogue revision.

The transaction must be idempotent using `import_candidate.created_album_id` or an operation UUID.

### Implemented import-review presentation (R5a)

Album-origin entry is implemented by `AlbumAttachmentEntryView`, presented from Album Detail with its fixed album ID. It reads existing import batches, excludes added/skipped proposals through `ImportAttachmentReview.pendingProposals`, and reuses the pairing component with a locked target. Its write callback deliberately uses the originating album ID rather than accepting a redirected UI target. Scanning is explicit through the shared `ScanRootPicker` (registered roots/contained folders only), whose optional started-batch callback retains the batch in this workspace; startup blocks duplicate clicks. Metadata analysis is a separate explicit action. Close leaves persisted scan/proposal data intact; successful attachment refreshes Album Detail. Mismatch alternatives navigate to normal Imports for matching or a separate album. No automatic root registration, metadata application, attachment, source mutation or schema change is added.

R5b attachment is now embedded as `ImportAttachmentReviewView`. `ImportAttachmentReview.canConfirm` requires acknowledgment and compatible evidence for the exact proposal/target, but is not an authorization token: the existing write transaction still revalidates status, structure and root-relative path uniqueness. Target/proposal/revision changes clear acknowledgment/evidence and cancel or invalidate old responses. The view searches the full active catalogue and shows preserved/new-track pairing with source paths collapsed individually. Explicit Attach blocks workspace mutations, reports failures inline, and refreshes evidence before retry. Success provides Open Album and advances review. Cancel/mismatch alternatives make no writes; no Force Attach exists. The obsolete attachment sheet is removed. Album-origin attachment remains pending; no schema, scanner or source-media semantics change.

R5b lookup now uses shared `MusicBrainzReleaseLookupView` for physical entry and import review. Import expands it in the selected candidate, using a result picker rather than a nested sidebar. Four typed query modes, generation/cancellation guards, full-detail loading and trusted-URL handling reuse the physical-entry implementation. Its async selection callback distinguishes physical draft filling from saving an import comparison reference through LibraryStore. Selection blocks overlapping workspace actions; a failed fetch/save keeps lookup available. Close/candidate changes invalidate searches. Lookup does not apply fields, create albums or upload audio. The explicit JPEG export remains user-directed and independent of managed-cover selection. Attachment still uses the existing dialog pending its next slice.

R5b supersedes the field-approval dialog described below: `ImportMetadataReviewView` is embedded under the pending candidate's actions. `ImportMetadataReviewDraft` starts with no selected fields, rejects another proposal's selection or added/skipped proposals, and masks unavailable/mismatched track-title choices. Apply uses the existing LibraryStore service, blocks workspace actions while running, and never creates an album. Failure retains choices for retry; success clears choices. Release replacement resets local choices; unsaved choices are not persistent preferences. Track comparisons are expandable. Lookup and attachment remain dialogs; their inline integration and album-origin attachment are still pending. No persistence schema or source-media behavior changes.

`ImportReviewPresentation` maps existing proposals to Needs Review (proposed), Ready (legacy approved), Skipped (dismissed), or Added (created album ID takes precedence). These are presentation categories, not new persisted states or permission for automatic import. `ImportReviewWorkspace` shows one selected candidate, grouped tracks and explicit Add/Link/Skip actions; source tags/paths and scan diagnostics remain expandable. Wide and compact layouts share the same selected detail. Selection/category preferences are device-local and recover when a selected item disappears. Successful Add/Skip advances to a pending item; errors preserve retry. Opening an album retains the mounted batch origin for Back. Metadata reading and saving block overlapping user actions. Existing LibraryStore/database transactions remain authoritative; there is no schema change or source-media mutation. MusicBrainz field approval and attachment pairing still use existing dialogs pending R5b integration.

The DEBUG-only `--import-review-fixture` variant registers an empty temporary offline root and synthetic references, with four review categories and no audio files. Normal startup is unchanged; Release refuses fixture flags/identifiers. This variant is an explicit exception to the default navigation fixture's no-root/no-asset composition, not authority to test against personal media.

## 9. File-scanning pipeline

### Enumeration

- Resolve and start security-scoped access for each selected root.
- Enumerate recursively off the main actor.
- Enforce registered-root containment using standardized paths plus symlink resolution and a component boundary; reject files/folders whose resolved target escapes the root.
- Treat CUE `FILE` values as relative references only: reject absolute, parent-directory, and NUL-containing values before resolving them against the CUE directory, then apply the same registered-root containment check.
- Ignore hidden/system files, package contents, and configured exclusions.
- Recognize supported audio by Uniform Type Identifier/content probe, not extension alone.
- Yield progress periodically by item count and current path.
- Support cancellation without discarding already persisted candidates.
- Persist recoverable errors per file; one corrupt file must not abort the root.

### Metadata extraction

For every audio file, collect:

- embedded album, album artist, track artist, title, disc/track number and totals;
- date/year, genre, composer and classical fields where present;
- MusicBrainz IDs, barcode, ISRC, compilation flag;
- duration, codec, container, sample rate, bit depth, channels, bitrate;
- embedded artwork references;
- root-relative path, size, modification time, resource ID, and quick signature.

Preserve raw tag values in the import candidate payload for diagnostics. Map them into normalized proposal fields without destroying the originals.

### Grouping

Group in descending confidence:

1. Exact embedded release ID.
2. Album ID plus disc identity.
3. Normalized album title + album artist + release year + compatible disc totals.
4. Folder boundary as a weak hint only.

Split one folder when strong album identity differs. Merge subfolders such as `CD1` and `CD2` when tags and totals indicate one edition. Never merge solely because files share a parent folder.

Flag uncertain groups instead of guessing. Persist the grouping reason and confidence for the review UI.

### Duplicate strategy

Use staged cost:

1. Exact existing root + relative path.
2. File resource ID where available.
3. Size + duration + quick signature.
4. Full SHA-256 for likely duplicates.
5. Chromaprint for audio-equivalent files with different encodings; do not treat differently mastered recordings as byte duplicates.

Hashing must be bounded, cancellable, and performed off the main actor.

## 10. Metadata matching and precedence

Suggested source order:

1. User-confirmed catalogue value
2. User-edited value
3. Confirmed exact-edition online match
4. Embedded file metadata
5. Folder/filename inference
6. AI/OCR proposal

Higher priority does not automatically overwrite lower priority. It decides which value is preselected in the comparison UI. The user can retain any existing value.

MusicBrainz requests must use an identifiable User-Agent, respect the current service rate limit, cache responses, coalesce duplicate requests, and retry transient errors with bounded exponential backoff. Provider failures must not block local import.

Matching score should consider barcode, catalogue number, release country/date, disc count, track count, track positions, normalized durations, titles, and contributors. Barcode/catalogue number exact matches are strong but still require confirmation when track lists conflict.

## 11. Metadata write-back

Do not implement tag writing in the initial scanner. When implemented:

1. Maintain an explicit supported container/tag matrix.
2. Present the exact files and field changes in a dry-run report.
3. Verify write permission and free space.
4. Create recoverable backups or replacement files according to format capability.
5. Write to a temporary sibling file when possible.
6. Re-read and verify tags and audio properties.
7. Atomically replace the original only after verification.
8. Keep a batch journal containing before/after state and errors.
9. Never rewrite audio frames merely to change metadata unless the format library requires it and the user has approved the risk.

Partial batch failure must be visible and resumable. Do not report success for the entire batch when one file fails.

## 12. Physical locations and box sets

Represent location paths through parent links rather than a single uncontrolled string. UI selection uses a tree with create/rename/move/delete operations, displays the complete path, and filters move targets to exclude the current node and all descendants.

Moving a location node changes the displayed path of all descendants without updating every album. Prevent deletion of a location with children or referenced by an album or box until the user moves those records. Reject self-parent and descendant-parent moves at the persistence layer, not only in the UI.

Box operations are transactional:

- Adding a member clears its direct location and sets `has_cd`.
- Removing a member requires a destination location or explicit unknown-location state.
- Moving the box changes only `box_set.physical_location_id`.
- Deleting a box requires the user to move, retain with unknown locations, or soft-delete its members.
- Reordering members updates positions without delete/reinsert identity changes.

## 13. Playback state machine

Keep playback state separate from SwiftUI view state:

```text
idle
  → preparing(track)
  → playing(track)
  ↔ paused(track)
  → preparing(nextTrack)
  → playing(nextTrack)

Any active state → failed(error, recoverableAction)
Any active state → idle
```

Queue state contains ordered track IDs, selected asset IDs when overridden, current index, shuffle seed/order, and repeat mode. Persist enough information to reconstruct the queue after relaunch.

Requirements:

- Resolve root and asset availability before preparing playback.
- Choose the preferred available asset; do not silently choose a lossy file over a preferred lossless file without indicating it.
- Pre-open/schedule the next compatible file for gapless transition.
- Handle different sample rates explicitly and show source versus output format.
- Recover from sleep/wake, output-device removal, and NAS disconnection.
- Update UI from a single observable playback controller on the main actor.
- Keep audio callbacks free of database and network work.
- Define previous-button behaviour: restart current track after a threshold, otherwise move to previous.
- Shuffle produces a stable order for the current session and avoids immediately replaying the current item.

### DSF playback decision (28 July 2026)

The Mac app supports DSF import and local playback by preserving the original `.dsf` file, reading its DSF header and optional ID3 metadata, then creating a private, replaceable **24-bit PCM WAV cache** for playback. The decoder downsamples common DSD rates to the nearest compatible high-resolution PCM rate (normally 176.4 kHz) using a local low-pass decimation filter. It never rewrites, relocates, uploads, or replaces the original DSF file.

First-play conversion and network file preparation must never block the main actor. The Mac prepares DSF conversion and `AVAudioPlayer` instances on a serial user-initiated loader, immediately acknowledges the command with `Now Loading “title”…`, and lets later selections supersede older work. This makes a slow NAS or large DSF file visible as application work rather than a frozen UI; it does not claim that network or conversion latency has disappeared.

During an uncached DSF conversion, progress is the fraction of declared DSF audio payload bytes processed. The Mac may estimate remaining conversion time from the observed rate, but must label that estimate as approximate. Reaching 100% ends the conversion measurement; the subsequent `AVAudioPlayer` open/prepare stage is displayed separately because AVFoundation does not expose byte progress for it. Cached DSF and ordinary audio opens may complete without a meaningful determinate interval. Progress callbacks must use the same playback-generation guard as completion so a superseded selection cannot update or start after a newer request.

Derived DSF-to-PCM files are governed by a user-configurable playback-cache budget. The default is **10 GiB** and Settings permits **2–100 GiB**. The app displays current bytes and conversion count, updates a cache hit's last-used timestamp, and removes the least recently used replaceable WAV conversions whenever a completed conversion or Settings inspection finds the budget exceeded. Lowering the budget trims immediately. **Clear DSF Cache** requires confirmation. Automatic and manual cleanup must ignore partial conversions and the conversion currently playing; cache maintenance and a new playback preparation cannot start concurrently. Cleanup never reads, edits, moves, or deletes a source DSF file, and a removed conversion is recreated on demand.

Native bit-perfect DSD output and DoP are deliberately deferred. They depend on the connected DAC, USB driver, macOS output path, and the supported device formats; a future implementation must enumerate the chosen output device, expose its capability, let the user explicitly select native/DoP/PCM output, and prove the active output mode rather than infer it from the source file.

## 14. Snapshot publication protocol

### Current JSON snapshot

The Mac publishes `manifest.json` and a versioned `catalogue-<publication>.json`.
The v1 manifest carries the publication sequence, catalogue revision, and
SHA-256 of the JSON. The companion verifies the JSON and activates it by
replacing its local manifest. The Mac retains the current publication and
three prior payloads. Scope is derived from NAS / iPad music roots.

### Companion cover thumbnails

Mac publication, companion caching, and offline rendering use the JSON
snapshot above.

#### Format and limits

- Add an optional `coverThumbnail` object to each published album. It
  contains `sha256` as exactly 64 lowercase hexadecimal characters and
  `byteCount` as a positive integer. The catalogue checksum covers this
  reference. Keep the v1 envelope and existing JSON schema number.
- Derive the filename from the digest. Store JPEG bytes as
  `SnapshotCovers-v1/<sha256>.jpg` beside the published catalogue and in the
  companion cache. The wire object carries no paths or filenames.
- Use a maximum of 320 pixels on either edge and 64 KiB per JPEG. Cap each
  catalogue at 64 MiB of unique thumbnail bytes and 4,096 distinct
  thumbnails. Identical bytes share a file. When a new thumbnail exceeds a
  limit, omit its reference and keep publishing the remaining catalogue.
- Existing clients ignore the optional field. The updated client reads
  earlier catalogues and unillustrated albums through the same code path.

#### Mac capture and publication

1. Under the existing transfer queue and catalogue admission, capture the
   publication JSON, revision, and selected front-cover paths for its
   included album IDs in one database actor call. Keep the paths in memory
   on the Mac. Resolve only regular files inside the managed artwork store.
   Skip missing files, symlinks, unmanaged legacy covers, and back covers.
2. While admission still protects the managed artwork tree from restore
   and reset, stage thumbnails in bounded memory on a background worker. Use an
   Image I/O downsample, apply the source orientation, and encode a new
   JPEG from pixels without copying source metadata. Start with an encoded
   input limit of 32 MiB and a source pixel limit of 64 million. Read
   bounded input and check dimensions before decode. Unsupported or
   oversized source images yield no cover reference.
3. Process album IDs in stable order. Deduplicate staged files by the
   SHA-256 of the generated JPEG and apply the publication budget to
   unique files. Release catalogue admission after local staging
   completes. Keep the transfer queue through the shared-folder write.
4. Verify existing shared blobs before reuse. Stage missing blobs beside
   their final destination and verify size and hash before atomic
   install. A corrupt regular blob in the dedicated directory may be
   atomically repaired with bytes matching its name. Refuse unsafe
   destination entries. Publish the catalogue JSON after its referenced
   blobs are ready, then switch the manifest last. A failed share write
   leaves the previous manifest active.
5. Determine publication identity from the final JSON, including cover
   references. A changed thumbnail can advance publication order at the
   same SQLite revision. Identical metadata and thumbnail bytes can reuse
   the current publication.
6. After successful activation and normal catalogue retention, protect
   the union of thumbnail digests referenced by the active and retained
   catalogue payloads. Skip thumbnail pruning if any retained payload
   cannot be read or its cover references cannot be validated. Prune
   only unreferenced canonical regular files inside the dedicated
   directory. Avoid following symlinks during reads, installation or
   cleanup. Unfinished transfers may leave unreferenced blobs for a
   later successful cleanup.

#### Companion refresh and offline use

1. Verify the manifest and catalogue JSON first. Validate digest syntax,
   declared byte counts, and the unique-file and total-byte budgets before
   reading thumbnails. Reject inconsistent references to the same digest.
2. For each unique reference, reuse a verified local blob or stage the
   shared file in bounded memory off the main actor. Read at most the
   declared byte count plus one byte, require exact size and SHA-256, and validate the JPEG
   and its dimensions before atomic cache install. Use the existing
   security-scoped source lease through refresh. Release staging on
   failure and preserve blobs referenced by the previous active cache.
3. Switch the local active manifest only after all referenced thumbnails
   are ready. Keep the previous verified catalogue and its covers on
   failure, including if retained remote files disappear during refresh.
   A manual refresh of the current publication checks its cover set so
   missing or corrupt local thumbnails can be repaired. Pruning starts
   after successful activation and preserves the new active cover set.
4. Open the verified local catalogue at launch independently of cover
   loading. Visible album rows and detail request their cover from the
   local cache. Use bounded background reads and decode, with a small
   digest-keyed decoded-image cache. A missing or corrupt local cover
   uses the same placeholder as an album with no reference. Artwork
   rendering makes no request to the sharing folder.

#### Implementation and acceptance

1. Implement Mac capture, bounded thumbnail generation, publication, and
   retention. Use a disposable catalogue with selected, legacy, missing,
   oversized, duplicate, and Mac-only artwork. Check orientation, privacy,
   repeated publication, a changed cover at the same catalogue revision,
   and a failed write before activation.
2. Implement companion verification, reuse, repair, and cleanup. Cover
   old snapshots, corrupt or missing source covers, invalid dimensions
   and lengths, unsafe entries, retention of shared digests, and
   same-publication repair. Test the Mac-produced wire format against the
   real companion decoder.
3. Render the cached covers in album rows and detail. Verify on a
   disposable iPad Simulator with the share unavailable, including an
   album with no cover and a cache with a damaged cover. Use the regular
   build and test checks. Track physical iPad and live SMB checks
   separately.

### Original SQLite proposal

#### Manifest

Publish `catalogue-manifest.json` similar to:

```json
{
  "formatVersion": 1,
  "schemaVersion": 1,
  "catalogueRevision": 154,
  "createdAt": "2026-07-22T07:15:30.000Z",
  "databaseFile": "catalogue-154.sqlite",
  "databaseBytes": 10485760,
  "sha256": "...",
  "minimumClientSchemaVersion": 1
}
```

#### Mac publish algorithm

1. Refuse to publish while a migration is incomplete.
2. Use SQLite's online-backup API to produce a consistent local temporary snapshot; never copy the live database file directly.
3. Run `PRAGMA integrity_check` against the snapshot.
4. Ensure no private bookmark data or Mac-only secrets are included in the published representation. Prefer a sanitized snapshot if device-local tables share the database.
5. Calculate size and SHA-256.
6. Upload/copy the database under a revisioned temporary NAS filename.
7. Verify the NAS copy by size and checksum.
8. Rename the database to its final revisioned name.
9. Write and verify a temporary manifest.
10. Rename the manifest last so clients never discover an incomplete publication.
11. Update local `last_published_revision` only after the manifest is committed.
12. Retain the latest N verified revisions; never delete the currently referenced snapshot.

Publishing is available explicitly and automatically. Automatic publishing runs after a debounced successful catalogue change and on orderly app quit, but it must never block quitting indefinitely. Coalesce repeated writes into one publication and surface a non-blocking error if the NAS is unavailable.

#### Read-only client algorithm

1. Open the last verified local snapshot immediately so launch does not depend on the NAS.
2. Check the manifest's SMB modification date in the background. If it is not newer than the device's recorded manifest date, stop without downloading it.
3. If newer, fetch the manifest and compare format, schema, catalogue revision, and checksum metadata.
4. If newer and compatible, download to a device-local temporary file.
5. Verify byte size, SHA-256, and SQLite integrity.
6. Close active readers, then atomically replace the local snapshot.
7. Reopen read-only and refresh repositories/UI.
8. On any failure, remove only the temporary download and keep the previous snapshot.
9. Show last sync time and a non-blocking error/retry action.

Client-local preferences such as root mappings or UI settings belong in a separate local preferences database, never inside the replaceable catalogue snapshot.

## 15. Relocation and availability

Root check order:

1. Resolve stored bookmark/root mapping.
2. Determine whether the root itself is reachable.
3. If unreachable, mark root offline and do not rewrite asset rows.
4. If reachable, verify referenced relative paths.
5. For missing files, search a user-selected replacement root using resource ID, quick signature, then content hash.
6. Present proposed relinks before committing ambiguous matches.

Relinking an entire root updates the root mapping once; asset relative paths remain stable. Individual relinking creates a reviewable proposal from a user-selected file inside the existing root; explicit approval changes only the stored relative path and records an edit event.

## 16. Library Health queries

The health screen uses independently refreshable sections:

- albums with derived status `partial`;
- assets `missing`, `invalid`, or `permissionRequired`;
- storage roots offline;
- likely duplicate assets grouped by hash/signature;
- albums without selected front artwork;
- albums whose expected track count differs from attached assets;
- import candidates not confirmed/ignored;
- failed import files and provider requests;
- soft-deleted records approaching permanent deletion;
- `catalogue_revision - last_published_revision` unpublished changes.

Each item must link to a repair action. Avoid a dashboard that reports problems without a way to resolve them.

## 17. Search behaviour

- Search is case-insensitive and diacritic-tolerant where practical, while displaying original text.
- Tokenize aliases and contributor credited names.
- The FTS5 index is rebuilt transactionally during migration and after successful catalogue revisions; query terms are normalized phrase-prefix tokens joined with AND, while the legacy LIKE predicates remain as a compatibility fallback.
- Exact barcode and catalogue-number matches rank first.
- Album title + edition label results show edition, year, country, CD/digital state, box name, and location so similar pressings are distinguishable.
- Soft-deleted records are excluded unless searching Recently Deleted.
- Search remains local and works offline on every client.

## 18. Phase 4 write-back and lyrics implementation

### Supported source-file matrix

| Source format | Write-back status | Notes |
|---|---|---|
| FLAC with Vorbis comments | Supported | TITLE, ALBUM, ARTIST, ALBUMARTIST, TRACKNUMBER, DISCNUMBER, and DATE are previewed and may be explicitly written. Encoded audio frames are copied without transcoding. |
| WAV + CUE | Catalogue-only | Cue parsing and playback remain supported; source files are not changed. |
| DSF | Catalogue-only | Playback conversion and ID3 reading remain supported; no tag writer is enabled. |
| AIFF, ALAC, MP3, other formats | Catalogue-only | A format-specific implementation and tests are required first. |

Each confirmed FLAC batch creates a full original copy in `Application Support/MusicLibrary/TagWriteBackups/<batch-id>/`, writes a temporary sibling FLAC, verifies the changed tags and FLAC stream properties, replaces only after verification, and saves a retained `journal.json`. The journal can restore untouched original files. Failed entries are visible in the journal and do not silently change later files.

Lyrics are persisted as manual plain text or synchronized LRC, with language, source, and user-edited state. The Mac editor uses a large multiline draft and bounded saved previews. Edit loads the existing UUID; New Lyrics creates another version. A stable draft UUID protects retry after a committed write whose catalogue reload failed; this avoids duplicate rows but does not promise a no-op revision on retry. Busy writes block repeat submissions, draft switching and dismissal. Dirty close/switch and saved deletion require confirmation. Read failure is distinct from no entries. Source/provider provenance is retained when manually corrected. No provider is enabled until the user chooses one and accepts its terms; lack of lyrics is normal for instrumental and classical recordings.

### Saved LRC timing contract

`SynchronizedLyrics` accepts `[minutes:ss]` or `[minutes:ss.fraction]`, with ASCII nonnegative minutes, seconds 00–59 and 1–3 fractional digits. Repeated leading timestamps expand one line; out-of-order cues are sorted and equal-time text is grouped in source order. Empty timestamped lines remain boundary cues. Standalone `ar/al/au/ti/by/re/ve/length/la` metadata is recognized; one signed integer `[offset:milliseconds]` applies globally, including when it follows lyrics. Positive offset advances timing (subtract from cue), negative delays; negative adjusted times clamp to zero and arithmetic overflow rejects the document. This explicit convention follows the [paroles parser's offset contract](https://github.com/Clarkkkk/paroles). Unknown tags, duplicate/malformed offsets, untimed nonblank lines, malformed timestamps or enhanced word tags reject timing for the entire document. No partial parse is used to hide text; original stored text is never rewritten and remains available even for valid timing.

The model caches parsed timelines on accepted track/revision reads, not progress ticks. The reader uses a stateless binary search at the existing published clock, so pause and backward/forward seek do not rely on incremental lyric state. `PlaybackController.lyricsTime` requires an active player and matching resolved queue position, and is nil during loading/Stop. `LyricsPlaybackClock` subtracts the selected CUE start and rejects positions outside its start-inclusive/end-exclusive bounds. Existing whole-file transport/progress and CUE lifecycle are unchanged; this slice adds no seek action or second clock. Follow controls scrolling only, not highlighting/playback; Reduce Motion suppresses scroll animation. Native long-document/performance/scrolling and actual CUE/audio acceptance remain separate checks.

## 19. Error handling

Use typed errors with a user action:

```swift
enum RecoveryAction {
    case retry
    case chooseFolder
    case reconnectStorage
    case reviewCandidate
    case openSettings
    case restorePreviousSnapshot
    case none
}
```

Log technical context without exposing API keys, bookmark blobs, lyrics, or full private paths unnecessarily. User-facing errors state what failed, what remains safe, and what can be done next.

Long operations report determinate progress when total work is known, otherwise current phase and item. Cancellation is cooperative and leaves persistent data in a valid resumable state.

## 19. Security and privacy

- Store provider API keys in Keychain on the Mac.
- Never include credentials in the published database or manifest.
- Use HTTPS for NAS services when traffic leaves a trusted LAN.
- Explain before uploading cover images, audio, or lyrics to an AI provider.
- Keep an AI request history with provider, model, purpose, timestamp, and resulting asset, but redact credentials.
- Make cloud features optional; catalogue, scan, search, and local playback must continue without them.
- Validate downloaded snapshot filenames and never construct arbitrary local paths from an untrusted manifest.

## 20. Migration policy

- Every schema change is an ordered, tested migration.
- Back up before migration.
- Migrations are transactional where SQLite permits.
- A failed migration leaves the previous database usable.
- Published manifests declare schema compatibility.
- An older read-only client refuses an incompatible snapshot and continues using its last compatible version.
- Maintain fixture databases for every released schema version and test forward migration.

## 21. Testing strategy

### Unit tests

- Album/box/location invariants
- Digital-status derivation and precedence
- Edition display-name formatting
- Search normalization and ranking
- Grouping-confidence rules
- Duplicate-candidate stages
- Queue shuffle/repeat/previous behaviour
- Snapshot manifest compatibility and validation

### Persistence tests

- All migrations from empty and previous fixtures
- Foreign-key and uniqueness constraints
- Idempotent import confirmation
- Soft delete and restoration
- Revision increment exactly once per use case
- FTS synchronization after create/edit/delete/restore

### Scanner fixtures

Include legal test files representing FLAC, ALAC/M4A, WAV, AIFF, MP3, multi-disc folders, mixed albums in one folder, compilations, classical metadata, Unicode titles, corrupt files, missing tags, conflicting release IDs, embedded artwork, and duplicate audio in different containers.

### Integration tests

- Scan → review → attach existing/create edition → search → play
- Box creation → member inheritance → move box → remove member
- Root offline → reconnect → relink
- Publish → interrupt client download → retain old snapshot → retry successfully
- Metadata comparison → selective acceptance → source files unchanged
- Backup → delete test database → restore relationships and counts

### Playback soak tests

- Several hours of sequential playback
- Gapless album boundaries
- Mixed sample rates and bit depths
- Sleep/wake
- Output DAC unplug/replug
- NAS temporarily unavailable
- Corrupt next track while queue continues safely

## 22. Implementation sequence for the coding model

Do not scaffold every future feature at once. Implement vertical slices in this order:

1. Domain IDs/enums/value types and validation tests.
2. SQLite migration 1, repositories, and persistence tests.
3. Basic Mac shell with Albums, album editor, structured locations, and local search.
4. Box sets and location inheritance.
5. External metadata provider protocol and MusicBrainz search/review.
6. Storage-root selection and security-scoped bookmark persistence.
7. Scanner enumeration and technical metadata extraction.
8. Persistent Import Inbox, grouping, and confirmation transactions.
9. Digital health and relinking.
10. Playback engine and persistent queue.
11. Playlists.
12. Library Health, edit history, Recently Deleted, and export.
13. Snapshot publisher and a command-line/read-only validation harness.
14. First read-only iPad client with SMB root mapping and snapshot download.
15. Tag write-back, lyrics, and AI only after the earlier gates pass.

For each slice:

1. Add or update the relevant specification test.
2. Implement the smallest complete use case.
3. Run unit and integration tests.
4. Manually verify with representative real-library copies.
5. Update schema/format documentation when behaviour changes.
6. Do not begin the next slice with failing tests or an unreviewed migration.

## 23. Questions that remain intentionally open

These require user choice or a technical spike; the coding model should not silently decide them:

- The exact format matrix for the later opt-in tag write-back feature (the catalogue-only initial release does not need one).

Until decided, keep these behind interfaces or configuration and use the simplest safe default described above.
