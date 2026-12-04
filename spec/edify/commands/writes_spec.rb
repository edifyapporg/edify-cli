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

    it "sends a dry run and prints the preview, the meeting as it would be, and how to save" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(answer(dry_run: true, changes: [added_talk]))

      out, err, status = run_cli(*args)

      expect([status, err]).to eq([0, ""])
      expect(sent(:post, "meetings/2026-12-06/talks",
                  { speaker: "Bartell, Randal", topic: "Hope", dry_run: true })).to have_been_made
      expect(out).to eq(<<~OUT)
        Preview (nothing saved yet):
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

        Run the same command with --commit to save.
      OUT
    end

    it "saves with --commit" do
      stub_request(:post, "#{api}/meetings/2026-12-06/talks").to_return(answer(dry_run: false, changes: [added_talk]))

      out, _err, status = run_cli(*args, "--commit")

      expect(status).to eq(0)
      expect(sent(:post, "meetings/2026-12-06/talks",
                  { speaker: "Bartell, Randal", topic: "Hope", dry_run: false })).to have_been_made
      expect(out).to start_with("Saved:\n  Add talk: 2. Bartell, Randal")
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

      expect(err.strip).to eq("Changing talks needs a bishopric role in Edify.")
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
end
