# Changelog

All notable changes to edify-cli are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.9.1] - 2026-12-20

### Changed

- The `speakers stale` heading joins several groups with "or" and separates the gender with a colon: "(male: deacons or gatherers_of_light only)" instead of "(male, deacons,gatherers_of_light only)" (#56).

## [0.9.0] - 2026-12-20

### Added

- `edify speakers stale --gender male|female` lists only members of that gender, with or without `--group`, before `--limit` applies. The heading names it, e.g. "(female, 70s only)" (#53).

## [0.8.0] - 2026-12-20

### Added

- `edify speakers stale --group` takes age bands as well as age groups: quorums and classes (`deacons`, `gatherers_of_light`, ...), young adults (`young_adults_18_24`, `young_adults_25_29`, `young_adults`) and decades from `30s` up. Several can be given, separated by commas. Edify checks the value, so the CLI no longer limits it to `primary`, `youth` and `adult` (#50).
- `edify speakers stale` and `edify members search` show each member's band in a `BAND` column (#50).

## [0.7.1] - 2026-12-15

### Changed

- Edify's refusals of `talks update`, `talks move` and `talks remove` name the CLI's options (`--new-position`, `--new-speaker`, `--speaker`) instead of the API's parameters, and a talk that has changed since you looked says to run `edify meetings show DATE` (#47).
- Resuming a member who isn't paused says "isn't paused" instead of "is already not paused" (#47).

## [0.7.0] - 2026-12-15

### Added

- `edify meetings update DATE` changes a meeting's type, scheduler, or who presides, conducts, leads the music, plays the organ and prays, showing a preview unless given `--commit`. The preview lists each field that would change (#37).
- `edify talks move` moves a talk to another place in its meeting, or to another meeting with `--new-date`, showing a preview unless given `--commit`. A move to another meeting shows the talk's date before and after (#37).
- `edify members pause NAME --until DATE` and `edify members resume NAME` pause and resume a member's speaking invitations, showing a preview unless given `--commit` (#37).
- `edify meetings list` shows each meeting's scheduler and number of songs, `edify hymns search` when each hymn was last sung, and `edify members search` the last day of a member's pause. `--json` already had these fields (#38).

### Changed

- When `songs set` finds no hymn with a title, or several, the preview note gives the `edify hymns search` command that finds its number (#35).
- Write previews now end with "Run the same command with --commit to make these changes." instead of "to save", which read oddly for deletions. The heading now reads "Preview (nothing changed yet):", and a committed change is headed "Done:" instead of "Saved:" (#36).

## [0.6.0] - 2026-12-05

### Added

- `edify hymns search [WORDS...]` looks up hymns by number or title, or lists the hymnbook (#26).
- The `songs set` preview notes a title that matches no hymn, or several (#26).
- `edify meetings delete DATE` deletes a meeting and its songs, showing a preview unless given `--commit`. A meeting with talks can't be deleted (#31).

### Changed

- Messages and the README say that clerks can create meetings and change talks, as Edify now allows (#27).

## [0.5.0] - 2026-12-04

### Added

- Commands that change meetings, each showing a preview unless given `--commit` (#22):
  - `edify meetings create DATE --type TYPE [--scheduler me|unassigned|NAME]`
  - `edify talks add --meeting DATE --speaker NAME [--topic T] [--purpose P]`
  - `edify talks update --meeting DATE --position N --speaker NAME [--new-speaker NAME] [--topic T] [--purpose P]`
  - `edify talks remove --meeting DATE --position N --speaker NAME`
  - `edify songs set --meeting DATE [--prelude ...] [--opening ...] [--sacrament ...] [--congregational ...] [--musical-number ...] [--closing ...] [--postlude ...]`

  They need a token with read and write access. A read-only token is refused with a message saying how to create one. If the talk in a position has changed since you looked, the error shows the talk there now.

### Changed

- `edify meetings show` lists the meeting's scheduler.

## [0.4.0] - 2026-11-23

### Added

- `edify members search QUERY [--limit N]`: members whose name contains every word of the query, with gender and age group. Explains which roles can search when yours can't (#17).
- `edify talks list [--speaker WORDS] [--purpose TEXT] [--from DATE] [--to DATE] [--limit N]`: your unit's talks, newest first, with date, speaker, purpose and topic (#20).

## [0.3.0] - 2026-11-23

### Added

- `edify status`: the server and where it comes from, where the token comes from (never the token itself), and whether the server accepts it. Exits 1 when it doesn't (#14).
- `edify logout`: removes the saved login and reminds you to revoke the token in Edify (#14).

## [0.2.0] - 2026-11-23

### Added

- `edify songs recent [--weeks N] [--limit N] [--song-type T]`: the hymns your unit has sung recently, most sung first, with the types each was sung as (#9).
- `edify meetings list [--from DATE] [--to DATE]`: your unit's meetings and their speakers (#9).
- `edify meetings show DATE`: one meeting's program, talks and songs, or "No meeting on DATE." when there isn't one (#9).

### Changed

- Dates given to `meetings` commands are checked as `YYYY-MM-DD` before any request is made (#9).

## [0.1.0] - 2026-11-23

### Added

- `edify login`: save a personal access token, checked against the server. Press Enter at the URL prompt to use https://www.edifyapp.org (#3, #7).
- `edify speakers stale [--months N] [--limit N] [--group G]`: members who haven't spoken recently, longest-waiting first, with gender and age group (#3).
- `edify version` and `edify help`.
- `--json` on data commands, `EDIFY_TOKEN` and `EDIFY_URL` overrides, and API errors on stderr with exit status 1 (#2, #3).
- The login is saved with owner-only permissions, and the token is sent only over HTTPS, except to localhost (#2).

[Unreleased]: https://github.com/edifyapporg/edify-cli/compare/v0.9.1...HEAD
[0.9.1]: https://github.com/edifyapporg/edify-cli/compare/v0.9.0...v0.9.1
[0.9.0]: https://github.com/edifyapporg/edify-cli/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/edifyapporg/edify-cli/compare/v0.7.1...v0.8.0
[0.7.1]: https://github.com/edifyapporg/edify-cli/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/edifyapporg/edify-cli/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/edifyapporg/edify-cli/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/edifyapporg/edify-cli/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/edifyapporg/edify-cli/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/edifyapporg/edify-cli/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/edifyapporg/edify-cli/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/edifyapporg/edify-cli/releases/tag/v0.1.0
