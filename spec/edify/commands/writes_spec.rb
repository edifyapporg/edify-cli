RSpec.describe Edify::Commands::Writes do
  let(:url) { "https://edify.example.org" }
  let(:api) { "#{url}/api/v1" }
  let(:meeting) do
    {
      date: "2026-12-06", meeting_type: "sacrament_meeting", scheduler: "Bishop Young",
      contributors: { presider: nil, conductor: nil, chorister: nil, organist: nil, opening_prayer: nil,
                      closing_prayer: nil },
      talks: [{ position: 1, speaker: "Smith, Jane", purpose: nil, topic: "Gratitude" },
              { position: 2, speaker: "Bartell, Randal", purpose: nil, topic: "Hope" }],
      songs: [{ song_type: "opening_hymn", title: "The Spirit of God #2" }]
    }
  end
  let(:added_talk) do
    { action: "create", record: "talk", before: nil, member_match: "none",
      after: { position: 2, speaker: "Bartell, Randal", purpose: nil, topic: "Hope" } }
  end

  before { Edify::Config.new.save(url: url, token: "edify_good") }

  def answer(dry_run:, changes:)
    { status: 200, body: { dry_run: dry_run, changes: changes, meeting: meeting }.to_json }
  end

  def sent(method, path, body)
    a_request(method, "#{api}/#{path}").with(body: body.to_json, headers: { "Content-Type" => "application/json" })
  end

  describe "talks add" do
    let(:args) { ["talks", "add", "--meeting", "2026-12-06", "--speaker", "Bartell, Randal", "--topic", "Hope"] }

    it "sends a dry run and prints the preview, the meeting as it would be, and how to commit it" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(answer(dry_run: true, changes: [added_talk]))

      out, err, status = run_cli(*args)

      expect([status, err]).to eq([0, ""])
      expect(sent(:post, "meetings/2026-12-06/talks",
                  { speaker: "Bartell, Randal", topic: "Hope", dry_run: true })).to have_been_made
      expect(out).to eq(<<~OUT)
        Preview (nothing changed yet):
          Add talk: 2. Bartell, Randal - "Hope" (no member has this name)

        2026-12-06  Sacrament meeting
        Scheduler: Bishop Young

        Program:
          (none)

        Talks:
          Smith, Jane - "Gratitude"
          Bartell, Randal - "Hope"

        Songs:
          Opening hymn: The Spirit of God #2

        Run the same command with --commit to make these changes.
      OUT
    end

    it "saves with --commit" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(answer(dry_run: false, changes: [added_talk]))

      out, _err, status = run_cli(*args, "--commit")

      expect(status).to eq(0)
      expect(sent(:post, "meetings/2026-12-06/talks",
                  { speaker: "Bartell, Randal", topic: "Hope", dry_run: false })).to have_been_made
      expect(out).to start_with("Done:\n  Add talk: 2. Bartell, Randal")
      expect(out).not_to include("--commit")
    end

    it "says when nothing needs to change" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(answer(dry_run: true, changes: []))

      out, _err, _status = run_cli(*args)

      expect(out).to start_with("Nothing to change: the meeting is already that way.\n")
      expect(out).not_to include("--commit")
    end

    it "prints the API's JSON with --json" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(answer(dry_run: true, changes: [added_talk]))

      out, _err, _status = run_cli(*args, "--json")

      expect(JSON.parse(out)).to include("dry_run" => true, "changes" => [JSON.parse(added_talk.to_json)])
    end

    it "explains a read-only token" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(
        status: 403, body: { error: { code: "insufficient_scope", message: "This API token can only read." } }.to_json
      )

      _out, err, status = run_cli(*args)

      expect(status).to eq(1)
      expect(err.strip).to eq("This API token can only read, so it can't change anything. Create a token with read " \
                              "and write access in Edify under Settings > API Tokens, then run `edify login` with it.")
    end

    it "explains a role that can't change talks" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(
        status: 403, body: { error: { code: "forbidden", message: "Your role does not have access to this." } }.to_json
      )

      _out, err, _status = run_cli(*args)

      expect(err.strip).to eq("Changing talks needs a bishopric or clerk role in Edify.")
    end
  end

  describe "talks update" do
    it "sends the current speaker and only the fields given" do
      stub_request(:patch, "#{api}/meetings/2026-12-06/talks/2").to_return(answer(dry_run: true, changes: []))

      _out, _err, status = run_cli("talks", "update", "--meeting", "2026-12-06", "--position", "2",
                                   "--speaker", "Jones, Sam", "--topic", "", "--new-speaker", "Lee, Ann")

      expect(status).to eq(0)
      expect(sent(:patch, "meetings/2026-12-06/talks/2",
                  { speaker: "Jones, Sam", new_speaker: "Lee, Ann", topic: "", dry_run: true })).to have_been_made
    end

    it "prints a change as before and after" do
      change = { action: "update", record: "talk",
                 before: { position: 2, speaker: "Jones, Sam", purpose: nil, topic: nil },
                 after: { position: 2, speaker: "Jones, Sam", purpose: nil, topic: "Faith" } }
      stub_request(:patch, "#{api}/meetings/2026-12-06/talks/2").to_return(answer(dry_run: true, changes: [change]))

      out, _err, _status = run_cli("talks", "update", "--meeting", "2026-12-06", "--position", "2",
                                   "--speaker", "Jones, Sam", "--topic", "Faith")

      expect(out).to include(%(  Change talk: 2. Jones, Sam -> 2. Jones, Sam - "Faith"\n))
    end

    it "shows the talk now in that position when the view is stale" do
      stub_request(:patch, "#{api}/meetings/2026-12-06/talks/2").to_return(
        status: 409, body: { error: { code: "conflict", message: "Position 2 is Lee, Ann's talk, not Jones, Sam's.",
                                      talk: { position: 2, speaker: "Lee, Ann", purpose: nil, topic: "Faith" } } }.to_json
      )

      _out, err, status = run_cli("talks", "update", "--meeting", "2026-12-06", "--position", "2",
                                  "--speaker", "Jones, Sam", "--topic", "Hope")

      expect(status).to eq(1)
      expect(err).to eq("Position 2 is Lee, Ann's talk, not Jones, Sam's.\nNow in position 2: Lee, Ann - \"Faith\"\n")
    end

    it "asks for something to change before calling the API" do
      _out, err, status = run_cli("talks", "update", "--meeting", "2026-12-06", "--position", "2",
                                  "--speaker", "Jones, Sam")

      expect(status).to eq(1)
      expect(err.strip).to eq("Give --new-speaker, --topic or --purpose to change.")
      expect(a_request(:patch, /talks/)).not_to have_been_made
    end
  end

  describe "talks remove" do
    it "sends a dry run naming the current speaker" do
      change = { action: "destroy", record: "talk", after: nil,
                 before: { position: 1, speaker: "Smith, Jane", purpose: nil, topic: "Gratitude" } }
      stub_request(:delete, "#{api}/meetings/2026-12-06/talks/1").to_return(answer(dry_run: true, changes: [change]))

      out, _err, status = run_cli("talks", "remove", "--meeting", "2026-12-06", "--position", "1",
                                  "--speaker", "Smith, Jane")

      expect(status).to eq(0)
      expect(sent(:delete, "meetings/2026-12-06/talks/1", { speaker: "Smith, Jane", dry_run: true })).to have_been_made
      expect(out).to include(%(  Remove talk: 1. Smith, Jane - "Gratitude"\n))
    end

    ["0", "1.5"].each do |position|
      it "refuses the position #{position} before calling the API" do
        _out, err, status = run_cli("talks", "remove", "--meeting", "2026-12-06", "--position", position,
                                    "--speaker", "Smith, Jane")

        expect(status).to eq(1)
        expect(err.strip).to eq("--position must be a whole number from 1.")
      end
    end
  end

  describe "songs set" do
    it "sends each type given: one value, several, or null for none" do
      stub_request(:put, "#{api}/meetings/2026-12-06/songs").to_return(answer(dry_run: true, changes: []))

      _out, _err, status = run_cli("songs", "set", "--meeting", "2026-12-06", "--opening", "2",
                                   "--prelude", "1001", "Air on the G String", "--musical-number", "none")

      expect(status).to eq(0)
      expect(sent(:put, "meetings/2026-12-06/songs",
                  { songs: { prelude: ["1001", "Air on the G String"], opening_hymn: "2", musical_number: nil },
                    dry_run: true })).to have_been_made
    end

    it "prints song changes" do
      changes = [{ action: "create", record: "song", before: nil,
                   after: { song_type: "opening_hymn", title: "The Spirit of God #2" } }]
      stub_request(:put, "#{api}/meetings/2026-12-06/songs").to_return(answer(dry_run: false, changes: changes))

      out, _err, _status = run_cli("songs", "set", "--meeting", "2026-12-06", "--opening", "2", "--commit")

      expect(out).to start_with("Done:\n  Add song: Opening hymn: The Spirit of God #2\n")
    end

    it "notes a title that matches no hymn, or several, and how to find its number" do
      changes = [{ action: "create", record: "song", before: nil, hymn_match: "none",
                   after: { song_type: "closing_hymn", title: "Called to Serv" } },
                 { action: "create", record: "song", before: nil, hymn_match: "several",
                   after: { song_type: "opening_hymn", title: "An Angel from on High" } },
                 { action: "create", record: "song", before: nil, hymn_match: "one",
                   after: { song_type: "sacrament_hymn", title: "As Now We Take the Sacrament #169" } }]
      stub_request(:put, "#{api}/meetings/2026-12-06/songs").to_return(answer(dry_run: true, changes: changes))

      out, _err, _status = run_cli("songs", "set", "--meeting", "2026-12-06", "--closing", "called to serv")

      expect(out).to include(
        "  Add song: Closing hymn: Called to Serv (no hymn has this title, so it's kept as given; " \
        "find its number with `edify hymns search called to serv`)\n",
        "  Add song: Opening hymn: An Angel from on High (several hymns have this title, so it's kept as given; " \
        "find the number to give with `edify hymns search an angel from on high`)\n",
        "  Add song: Sacrament hymn: As Now We Take the Sacrament #169\n"
      )
    end

    it "suggests search words without punctuation, so they need no shell quoting" do
      changes = [{ action: "create", record: "song", before: nil, hymn_match: "none",
                   after: { song_type: "closing_hymn", title: "I’ll Go Where You Want Me to Go!" } },
                 { action: "create", record: "song", before: nil, hymn_match: "none",
                   after: { song_type: "opening_hymn", title: "Come, Come, Ye Saints (Brother's arrangement)" } }]
      stub_request(:put, "#{api}/meetings/2026-12-06/songs").to_return(answer(dry_run: true, changes: changes))

      out, _err, _status = run_cli("songs", "set", "--meeting", "2026-12-06", "--closing", "x")

      expect(out).to include("`edify hymns search ill go where you want me to go`",
                             "`edify hymns search come come ye saints brothers arrangement`")
    end

    it "asks for at least one song type" do
      _out, err, status = run_cli("songs", "set", "--meeting", "2026-12-06")

      expect(status).to eq(1)
      expect(err.strip).to eq("Give at least one song type, such as --opening 2.")
    end

    it "refuses none mixed with songs" do
      _out, err, _status = run_cli("songs", "set", "--meeting", "2026-12-06", "--prelude", "none", "1001")
      expect(err.strip).to eq('--prelude takes "none" on its own, to remove that type\'s songs.')
    end
  end

  describe "meetings create" do
    it "sends the date, type and scheduler as a dry run" do
      change = { action: "create", record: "meeting", before: nil,
                 after: { date: "2026-12-06", meeting_type: "testimony_meeting", scheduler: nil } }
      stub_request(:post, "#{api}/meetings").to_return(answer(dry_run: true, changes: [change]))

      out, _err, status = run_cli("meetings", "create", "2026-12-06", "--type", "testimony_meeting",
                                  "--scheduler", "unassigned")

      expect(status).to eq(0)
      expect(sent(:post, "meetings", { date: "2026-12-06", meeting_type: "testimony_meeting",
                                       scheduler: "unassigned", dry_run: true })).to have_been_made
      expect(out).to start_with("Preview (nothing changed yet):\n  Add meeting: 2026-12-06 Testimony meeting, " \
                                "scheduler unassigned\n")
    end

    it "leaves the scheduler out when not given, so Edify's default applies" do
      stub_request(:post, "#{api}/meetings").to_return(answer(dry_run: true, changes: []))

      run_cli("meetings", "create", "2026-12-06", "--type", "sacrament_meeting")

      expect(sent(:post, "meetings", { date: "2026-12-06", meeting_type: "sacrament_meeting",
                                       dry_run: true })).to have_been_made
    end

    it "explains a role that can't create meetings" do
      stub_request(:post, "#{api}/meetings").to_return(
        status: 403, body: { error: { code: "forbidden", message: "Your role does not have access to this." } }.to_json
      )

      _out, err, _status = run_cli("meetings", "create", "2026-12-06", "--type", "sacrament_meeting")

      expect(err.strip).to eq("Creating meetings needs a bishopric, clerk or music role in Edify.")
    end

    it "requires the meeting type" do
      _out, err, status = run_cli("meetings", "create", "2026-12-06")

      expect(status).to eq(1)
      expect(err).to include("--type")
      expect(a_request(:post, /meetings/)).not_to have_been_made
    end
  end

  describe "meetings delete" do
    let(:deleted) do
      [{ action: "destroy", record: "meeting", after: nil,
         before: { date: "2026-12-06", meeting_type: "sacrament_meeting", scheduler: "Bishop Young" } },
       { action: "destroy", record: "song", after: nil,
         before: { song_type: "opening_hymn", title: "The Spirit of God #2" } }]
    end

    def deletion(dry_run:)
      { status: 200, body: { dry_run: dry_run, changes: deleted, meeting: nil }.to_json }
    end

    it "sends a dry run and lists the meeting and songs that would be deleted, with no program after" do
      stub_request(:delete, "#{api}/meetings/2026-12-06").to_return(deletion(dry_run: true))

      out, _err, status = run_cli("meetings", "delete", "2026-12-06")

      expect(status).to eq(0)
      expect(sent(:delete, "meetings/2026-12-06", { dry_run: true })).to have_been_made
      expect(out).to eq(<<~OUT)
        Preview (nothing changed yet):
          Remove meeting: 2026-12-06 Sacrament meeting, scheduler Bishop Young
          Remove song: Opening hymn: The Spirit of God #2

        Run the same command with --commit to make these changes.
      OUT
    end

    it "deletes with --commit" do
      stub_request(:delete, "#{api}/meetings/2026-12-06").to_return(deletion(dry_run: false))

      out, _err, status = run_cli("meetings", "delete", "2026-12-06", "--commit")

      expect(status).to eq(0)
      expect(sent(:delete, "meetings/2026-12-06", { dry_run: false })).to have_been_made
      expect(out).to start_with("Done:\n  Remove meeting: 2026-12-06")
      expect(out).not_to include("--commit")
    end

    it "shows Edify's refusal of a meeting with talks" do
      message = "The meeting on 2026-12-06 has 2 talks, so it can't be deleted. Remove its talks first, then delete " \
                "the meeting."
      stub_request(:delete, "#{api}/meetings/2026-12-06").to_return(
        status: 422, body: { error: { code: "invalid_request", message: message } }.to_json
      )

      _out, err, status = run_cli("meetings", "delete", "2026-12-06")

      expect([err.strip, status]).to eq([message, 1])
    end

    it "explains a role that can't delete meetings" do
      stub_request(:delete, "#{api}/meetings/2026-12-06").to_return(
        status: 403, body: { error: { code: "forbidden", message: "Your role does not have access to this." } }.to_json
      )

      _out, err, _status = run_cli("meetings", "delete", "2026-12-06")

      expect(err.strip).to eq("Deleting meetings needs a bishopric or clerk role in Edify.")
    end

    it "checks the date before any request" do
      _out, err, status = run_cli("meetings", "delete", "next-sunday")

      expect(status).to eq(1)
      expect(err.strip).to eq("DATE must be a date written as YYYY-MM-DD.")
      expect(a_request(:delete, /meetings/)).not_to have_been_made
    end
  end
end
