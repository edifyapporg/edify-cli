# edify-cli

A command-line client for the [Edify](https://github.com/edifyapporg/edify) API, for ward leaders, power users and coding agents.

It reads from the API and formats the answer, and with `--commit` it makes changes to meetings, talks and songs, and pauses members' speaking invitations. Who can see or change what, and which members are included, is decided by the Edify server.

## Install

Requires Ruby 4.0 or newer.

```sh
gem install edify-cli
```

Update with `gem update edify-cli`. [CHANGELOG.md](CHANGELOG.md) says what changed in each version. Each [GitHub release](https://github.com/edifyapporg/edify-cli/releases) also has the gem attached, with its SHA-256 checksum.

## Log in

1. In Edify ([www.edifyapp.org](https://www.edifyapp.org)), open **Settings > API Tokens**, create a token, and copy it. It is shown only once.
2. Run:

   ```sh
   edify login
   ```

   Press Enter to use the production server, `https://www.edifyapp.org`, or type another Edify server's URL. Then paste the token. The CLI checks them against the server and saves them to `~/.config/edify/config.yml` (or `$XDG_CONFIG_HOME/edify/config.yml`), readable only by you.

To skip the prompts: `edify login --token edify_...` (add `--url http://localhost:3000` for a development server).

To check which server and token the CLI is using, and whether the server accepts the token (the token itself is never shown):

```sh
$ edify status
Server: https://www.edifyapp.org (from the saved login)
Token:  from /Users/you/.config/edify/config.yml, saved 2026-11-23
Check:  accepted
```

`edify status` exits 0 when the token is accepted and 1 otherwise.

To stop using a token, run `edify logout` to remove the saved login, then revoke the token in Edify under **Settings > API Tokens**. Logging out alone doesn't revoke it.

## Commands

### `edify speakers stale`

Members of your unit who have not spoken in sacrament meeting recently, longest-waiting first. Members already scheduled to speak, and members whose invitations are paused, are left out.

```sh
$ edify speakers stale --months 12 --group deacons,gatherers_of_light
Not spoken since 2025-11-23, the last 12 months (deacons or gatherers_of_light only):
NAME         GENDER  GROUP  BAND                LAST_TALK
Roe, Samuel  male    youth  deacons             never
Poe, Ada     female  youth  gatherers_of_light  2024-06-02
```

| Option | Meaning |
|---|---|
| `--months N` | How many months counts as stale, 1 to 120 (default 12) |
| `--limit N` | Most members to list, 1 to 200 (default 25) |
| `--group G` | Only these age groups or bands, separated by commas (see below) |
| `--gender G` | Only `male` or `female` members, with or without `--group` |
| `--json` | Print the API's JSON instead of a table |

`--group` takes any of these, or several separated by commas:

- an age group: `primary`, `youth` or `adult`
- a quorum or class: `deacons`, `teachers`, `priests`, `builders_of_faith`, `messengers_of_hope` or `gatherers_of_light`
- young adults: `young_adults_18_24`, `young_adults_25_29`, or `young_adults` for both
- a decade from `30s` up, such as `70s`

`--gender` narrows whatever `--group` returns before `--limit` applies, so `edify speakers stale --group 70s --gender female` finds sisters in their 70s even where many brothers that age have waited longer.

Youth bands go by the age a member turns this year, and members become adults on June 1 of the year they turn 18. `BAND` shows each member's band: a quorum or class, a young adult band, or a decade. Edify checks `--group`, and an unknown value is refused with a message listing the values it accepts.

Needs a bishopric or clerk role in Edify.

### `edify songs recent`

The hymns your unit has sung in sacrament meeting over the last few weeks, ending today: most sung first, then most recently sung, with the types each was sung as. Prelude and postlude are not counted.

```sh
$ edify songs recent --weeks 8 --song-type sacrament_hymn
Sung since 2026-09-28, the last 8 weeks (sacrament_hymn only):
TITLE                      TIMES  LAST_SUNG   TYPES
As Bread Is Broken #1007   1      2026-11-22  sacrament_hymn
```

| Option | Meaning |
|---|---|
| `--weeks N` | How many weeks back to count, 1 to 104 (default 12) |
| `--limit N` | Most hymns to list, 1 to 200 (default 50) |
| `--song-type T` | Only `opening_hymn`, `sacrament_hymn`, `congregational_hymn`, `musical_number` or `closing_hymn` |
| `--json` | Print the API's JSON instead of a table |

### `edify hymns search [WORDS...]`

Looks up hymns in the hymnbook, in number order. A number finds that hymn, and words find the hymns whose title has each of them, or a word starting with it, in any order and ignoring case and punctuation (`firm found` works too):

```sh
$ edify hymns search firm foundation
NUMBER  TITLE                  LAST_SUNG
85      How Firm a Foundation  2026-10-04
```

`LAST_SUNG` is the date of your unit's last meeting, up to today, that sang the hymn, not counting prelude or postlude, or `never`. It helps pick a hymn the unit hasn't sung lately.

With no words, it lists the hymnbook: `edify hymns search --limit 1000` lists all of it. A number may be written with `#`, quoted so the shell doesn't treat it as a comment (`"#85"`). A title as Edify stores it, such as "How Firm a Foundation #85" from `edify meetings show`, finds that hymn. Some titles have more than one number ("An Angel from on High" is 13 and 328), so check the number before using it. `--limit N` (at least 1, default 50) and `--json` work as elsewhere. Every role can search.

### `edify meetings list` and `edify meetings show DATE`

`list` shows your unit's meetings with each one's type, scheduler (`unassigned` when there is none), number of songs and speakers. `--from` defaults to today and `--to` to 84 days later, and the range may cover at most 366 days. `show` prints one meeting: its scheduler, who presides, conducts, leads the music and prays, its talks in order and its songs in program order.

```sh
$ edify meetings list --from 2026-11-01 --to 2026-11-30
$ edify meetings show 2026-11-08
```

Dates are written `YYYY-MM-DD`. Both commands take `--json`.

Songs and meetings are available to every role in your unit.

### `edify members search QUERY`

Finds members of your unit whose name contains every word of QUERY, in any order. Names are recorded as "Last, First", so this finds "Smith, Jane":

```sh
$ edify members search jane smith
NAME         GENDER  GROUP  BAND  PAUSED_UNTIL
Smith, Jane  female  adult  40s   2027-06-30
```

Shows name, gender, age group and band (as in `speakers stale`), and `PAUSED_UNTIL`, the last day of a pause on the member's speaking invitations, while one is in effect (blank otherwise). `--json` also gives `paused_on` and `paused_by`, when the pause was set and by whom. Pause and resume invitations with `members pause` and `members resume`. `--limit N` (1 to 100, default 25) and `--json` work as elsewhere. Needs a bishopric or clerk role, the same roles that see the Members page in Edify.

### `edify talks list`

Your unit's sacrament meeting talks, newest first, with the meeting date, speaker, purpose and topic. Long topics are shortened in the table, and `--json` has them in full.

```sh
$ edify talks list --speaker "jane smith"
$ edify talks list --purpose missionary --from 2026-01-01
```

| Option | Meaning |
|---|---|
| `--speaker WORDS` | Every word must appear in the speaker's name ("Last, First") |
| `--purpose TEXT` | Part of the purpose, e.g. `missionary` or `youth` |
| `--from DATE`, `--to DATE` | Meeting dates to include, `YYYY-MM-DD` |
| `--limit N` | Most talks to list, 1 to 200 (default 50) |
| `--json` | Print the API's JSON instead of a table |

Needs a bishopric or clerk role, the same roles that see the Talks page in Edify.

### Making changes: meetings, talks, songs and pauses

These commands change your unit's meetings, and pause members' speaking invitations. **Each one only shows a preview unless you add `--commit`**: what would change, then the meeting as it would look. A deletion or a pause shows only the changes. Run the same command again with `--commit` to make the change. They need a token with read and write access, created in Edify under **Settings > API Tokens**. A read-only token is refused with a message saying so.

```sh
$ edify meetings create 2026-12-06 --type testimony_meeting
$ edify meetings update 2026-12-06 --conductor "Brother Example" --organist ""
$ edify talks add --meeting 2026-12-13 --speaker "Smith, Jane" --topic "Gratitude"
$ edify talks update --meeting 2026-12-13 --position 2 --speaker "Jones, Sam" --new-speaker "Lee, Ann"
$ edify talks move --meeting 2026-12-13 --position 3 --speaker "Lee, Ann" --new-position 1
$ edify talks move --meeting 2026-12-13 --position 1 --speaker "Lee, Ann" --new-date 2026-12-20
$ edify talks remove --meeting 2026-12-13 --position 2 --speaker "Lee, Ann" --commit
$ edify songs set --meeting 2026-12-13 --opening 2 --sacrament 169 --closing "Called to Serve"
$ edify songs set --meeting 2026-12-13 --prelude 1001 "Air on the G String" --musical-number none
$ edify meetings delete 2026-12-06
$ edify members pause "Smith, Jane" --until 2027-06-30
$ edify members resume "Smith, Jane"
```

- **`meetings create DATE --type TYPE`** requires the type: `sacrament_meeting`, `testimony_meeting`, `ward_conference`, `stake_conference`, `general_conference`, `primary_program` or `musical_testimony`. `--scheduler` is the bishopric member who finds the speakers: `me`, `unassigned`, or a bishopric member's name. Left out, it's you if you're in the bishopric, otherwise unassigned. Needs a bishopric, clerk or music role.
- **`meetings update DATE`** changes only the options given: `--type`, `--scheduler`, and who takes part, by name: `--presider`, `--conductor`, `--chorister`, `--organist`, `--opening-prayer` and `--closing-prayer`. An empty name (`--organist ""`) clears one. The preview lists each field that would change. Needs a bishopric, clerk or music role; changing `--scheduler` needs a bishopric or clerk role.
- **`meetings delete DATE`** deletes the meeting with its songs, and the preview lists each one. A meeting with talks can't be deleted: remove them first with `talks remove`. Needs a bishopric or clerk role.
- **`talks add`** puts the speaker at the end of the program. The preview warns when the name matches no member, or several. Talks need a bishopric or clerk role.
- **`talks update`**, **`talks move`** and **`talks remove`** name a talk by `--position` and the speaker now there (`--speaker`), as `edify meetings show` lists them. If someone else is in that position now, nothing changes and the error shows who is. `update` changes only the options given, and `--topic ""` empties a topic.
- **`talks move`** takes `--new-position` to move a talk within its meeting, and the talks in between shift one place. With `--new-date`, the talk moves with its speaker, topic and purpose to that date's meeting, at `--new-position` or at the end, and the talks left behind move up. That meeting must exist, and a speaker who already has a talk there is refused.
- **`songs set`** takes `--prelude`, `--opening`, `--sacrament`, `--congregational`, `--musical-number`, `--closing` and `--postlude`.
  - Each option takes a hymn number, a title, several of either in program order, or `none` to remove that type's songs.
  - For `--opening`, `--sacrament`, `--congregational` and `--closing`, a hymn's whole title is stored with its number ("how firm a foundation" becomes "How Firm a Foundation #85"). The preview notes a title that matches no hymn, or several, stores it as given, and gives the `edify hymns search` command that finds its number. Titles for `--prelude`, `--musical-number` and `--postlude` are always stored as given.
  - A value replaces every song of its type, and types not given stay as they are.
  - Needs a bishopric or music role.
- **`members pause NAME --until DATE`** pauses a member's speaking invitations, as the buttons on a member's page in Edify do: the member is left out of `speakers stale` until the pause ends. NAME is one argument, written as `members search` shows it, in quotes. `--until` is the pause's last day: after today and at most two years ahead. **`members resume NAME`** ends a pause. Both need a bishopric role.

The meeting must exist before talks or songs can be added; create it with `edify meetings create`. Every write command takes `--json`.

### Other commands

- `edify status`, `edify logout` (see [Log in](#log-in))
- `edify version`
- `edify help [COMMAND]` lists the commands, or a group's commands (`edify help talks`)
- `--help` after any command shows its options and a full description, e.g. `edify hymns search --help`

## For scripts and coding agents

- Every data command takes `--json`, which prints the API's response unchanged.
- Write commands send `dry_run: true` unless given `--commit`, so a script or agent can show the preview and commit only after a person confirms. Repeating a committed command is safe: it changes nothing, or it's refused. `meetings create` is refused because the date has a meeting now, `meetings delete` because it doesn't, and `talks move` and `talks remove` because the speaker named is no longer in that position. Repeating `members pause` or `members resume` changes nothing.
- `EDIFY_TOKEN` (and `EDIFY_URL`, if not the production server) override the saved login, so a script can run without `edify login`.
- Errors go to stderr with exit status 1. The message is usually the API's own, for example `months must be a whole number from 1 to 120.` A few are reworded in the CLI's terms, such as which roles a command needs, or `--until` for the API's `paused_until`.

## Security

- The token is sent only as an `Authorization: Bearer` header, and only over HTTPS. Plain `http://` is allowed just for `localhost`, for development.
- The saved config file is created with mode `0600` in a `0700` directory.
- A token can only read unless it was created with read and write access, and Edify never returns member notes, phone numbers, email addresses, ages or birthdates through the API.

## Development

```sh
bundle install
bundle exec rake    # specs and RuboCop
```

Edify issue: [edifyapporg/edify#320](https://github.com/edifyapporg/edify/issues/320). Part of [#315](https://github.com/edifyapporg/edify/issues/315).

Record each user-visible change under **Unreleased** in [CHANGELOG.md](CHANGELOG.md) in the PR that makes it.

## Releasing

Versions follow [Semantic Versioning](https://semver.org/): a new command or option is a minor release (0.2.0 to 0.3.0), and a fix is a patch release (0.2.0 to 0.2.1). Publishing uses RubyGems [trusted publishing](https://guides.rubygems.org/trusted-publishing/), so no API key is stored anywhere.

1. **Release PR.** On a branch, bump `Edify::VERSION` in `lib/edify/version.rb`. In `CHANGELOG.md`, rename **Unreleased** to the new version with the release date, add an empty **Unreleased** above it, and update the comparison links at the bottom. Open a PR and merge it.
2. **Run the Release workflow** on `main`, from **Actions > Release > Run workflow** or with:

   ```sh
   gh workflow run release.yml --ref main
   ```

   It runs the specs, then `rake release`: it creates and pushes the `v0.3.0` tag and pushes the gem to RubyGems.org, with an attestation. If the `rubygems` environment requires a reviewer, approve the run when asked.
3. **Publish the GitHub release** with the version's changelog section and the checksum as notes, attaching the gem fetched from RubyGems, so both places carry the same file:

   ```sh
   gem fetch edify-cli -v 0.3.0 && shasum -a 256 edify-cli-0.3.0.gem
   gh release create v0.3.0 --verify-tag --title "edify-cli 0.3.0" --notes-file NOTES.md edify-cli-0.3.0.gem
   ```
4. **Check it.** Install the new version into a throwaway gem home and confirm `edify version`:

   ```sh
   (export GEM_HOME="$(mktemp -d)" GEM_PATH=""; gem install edify-cli -v 0.3.0 && "$GEM_HOME/bin/edify" version)
   ```

A published version is never changed or reused. A mistake is fixed in a new patch release.

## License

MIT. See [LICENSE.md](LICENSE.md).
