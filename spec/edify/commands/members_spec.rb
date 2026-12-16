RSpec.describe Edify::Commands::Members do
  let(:url) { "https://edify.example.org" }
  let(:endpoint) { "#{url}/api/v1/members" }
  let(:body) do
    {
      query: "jane smith", limit: 25,
      members: [
        { name: "Smith, Jane", gender: "female", group: "adult", band: "40s", paused_until: "2027-06-30",
          paused_on: "2026-12-01", paused_by: "Bishop Young" },
        { name: "Smithson, Jane Ann", gender: "female", group: "youth", band: "messengers_of_hope", paused_until: nil,
          paused_on: nil, paused_by: nil },
      ]
    }
  end

  before { Edify::Config.new.save(url: url, token: "edify_good") }

  describe "members search" do
    it "joins the words into one query and prints a table, with the last day of any pause" do
      stub_request(:get, "#{endpoint}?q=jane+smith").with(headers: { "Authorization" => "Bearer edify_good" })
                                                    .to_return(status: 200, body: body.to_json)

      out, err, status = run_cli("members", "search", "jane", "smith")

      expect([status, err]).to eq([0, ""])
      expect(out).to eq(<<~TABLE)
        NAME                GENDER  GROUP  BAND                PAUSED_UNTIL
        Smith, Jane         female  adult  40s                 2027-06-30
        Smithson, Jane Ann  female  youth  messengers_of_hope
      TABLE
    end

    it "passes --limit through" do
      stub_request(:get, "#{endpoint}?q=smith&limit=1").to_return(status: 200, body: body.merge(limit: 1).to_json)

      _out, _err, status = run_cli("members", "search", "smith", "--limit", "1")

      expect(status).to eq(0)
    end

    it "says when nothing matches" do
      stub_request(:get, "#{endpoint}?q=nobody").to_return(status: 200,
                                                           body: { query: "nobody", limit: 25, members: [] }.to_json)

      out, _err, status = run_cli("members", "search", "nobody")

      expect([out, status]).to eq(["No members match \"nobody\".\n", 0])
    end

    it "prints the API's JSON with --json" do
      stub_request(:get, "#{endpoint}?q=jane+smith").to_return(status: 200, body: body.to_json)

      out, _err, status = run_cli("members", "search", "jane", "smith", "--json")

      expect(status).to eq(0)
      expect(JSON.parse(out)).to eq(JSON.parse(body.to_json))
    end

    it "explains which roles can search when the API refuses the user's role" do
      stub_request(:get, "#{endpoint}?q=smith").to_return(
        status: 403, body: { error: { code: "forbidden", message: "Your role does not have access to this." } }.to_json
      )

      _out, err, status = run_cli("members", "search", "smith")

      expect(status).to eq(1)
      expect(err.strip).to eq(Edify::Commands::Members::FORBIDDEN)
    end

    it "prints the API's message for other errors" do
      stub_request(:get, "#{endpoint}?q=a").to_return(
        status: 422, body: { error: { code: "invalid_request", message: "q must be from 2 to 100 characters." } }.to_json
      )

      _out, err, status = run_cli("members", "search", "a")

      expect([err.strip, status]).to eq(["q must be from 2 to 100 characters.", 1])
    end

    it "asks for a name before calling the API" do
      _out, err, status = run_cli("members", "search")

      expect(status).to eq(1)
      expect(err).to include("Give part of a name to search for")
      expect(a_request(:any, //)).not_to have_been_made
    end
  end

  describe "members pause and resume" do
    let(:pause_url) { "#{url}/api/v1/members/pause" }

    def not_paused = { member: "Example, Jane", paused_until: nil }
    def paused = { member: "Example, Jane", paused_until: "2027-06-30" }

    def pause_answer(dry_run:, before:, after:)
      changes = before == after ? [] : [{ action: "update", record: "member_pause", before: before, after: after }]
      { status: 200, body: { dry_run: dry_run, changes: changes, pause: after }.to_json }
    end

    def sent(body)
      a_request(:post, pause_url).with(body: body.to_json, headers: { "Content-Type" => "application/json" })
    end

    def refusal(status, code, message)
      { status: status, body: { error: { code: code, message: message } }.to_json }
    end

    it "previews a pause as a dry run, with no meeting" do
      stub_request(:post, pause_url).to_return(pause_answer(dry_run: true, before: not_paused, after: paused))

      out, err, status = run_cli("members", "pause", "example, jane", "--until", "2027-06-30")

      expect([status, err]).to eq([0, ""])
      expect(sent({ member: "example, jane", paused_until: "2027-06-30", dry_run: true })).to have_been_made
      expect(out).to eq(<<~OUT)
        Preview (nothing changed yet):
          Change invitation pause for Example, Jane: not paused -> paused until 2027-06-30

        Run the same command with --commit to make these changes.
      OUT
    end

    it "ends a pause with resume, sending a null date" do
      stub_request(:post, pause_url).to_return(pause_answer(dry_run: false, before: paused, after: not_paused))

      out, _err, _status = run_cli("members", "resume", "Example, Jane", "--commit")

      expect(sent({ member: "Example, Jane", paused_until: nil, dry_run: false })).to have_been_made
      expect(out).to eq("Done:\n  Change invitation pause for Example, Jane: paused until 2027-06-30 -> not paused\n")
    end

    it "says when the member is already paused that way" do
      stub_request(:post, pause_url).to_return(pause_answer(dry_run: true, before: paused, after: paused))

      out, _err, _status = run_cli("members", "pause", "Example, Jane", "--until", "2027-06-30")

      expect(out).to eq("Nothing to change: Example, Jane is already paused until 2027-06-30.\n")
    end

    it "says when a member to resume isn't paused" do
      stub_request(:post, pause_url).to_return(pause_answer(dry_run: true, before: not_paused, after: not_paused))

      out, _err, _status = run_cli("members", "resume", "Example, Jane")

      expect(out).to eq("Nothing to change: Example, Jane isn't paused.\n")
    end

    it "prints the API's JSON with --json" do
      stub_request(:post, pause_url).to_return(pause_answer(dry_run: true, before: not_paused, after: paused))

      out, _err, _status = run_cli("members", "pause", "Example, Jane", "--until", "2027-06-30", "--json")

      expect(JSON.parse(out)["pause"]).to eq("member" => "Example, Jane", "paused_until" => "2027-06-30")
    end

    it "requires --until and checks it before any request" do
      _out, missing_err, _status = run_cli("members", "pause", "Example, Jane")
      _out, bad_err, status = run_cli("members", "pause", "Example, Jane", "--until", "June 30")

      expect(missing_err).to include("--until")
      expect([status, bad_err.strip]).to eq([1, "--until must be a date written as YYYY-MM-DD."])
      expect(a_request(:post, pause_url)).not_to have_been_made
    end

    it "explains that pausing needs a bishopric role" do
      stub_request(:post, pause_url).to_return(refusal(403, "forbidden", "Your role does not have access to this."))

      _out, err, _status = run_cli("members", "resume", "Example, Jane")

      expect(err.strip).to eq("Pausing invitations needs a bishopric role in Edify, as on a member's page.")
    end

    it "points a name that matches no member to members search" do
      stub_request(:post, pause_url).to_return(
        refusal(404, "not_found", "No member of the ward is named Example, Jan. Use search_members to see how the " \
                                  "name is recorded.")
      )

      _out, err, _status = run_cli("members", "pause", "Example, Jan", "--until", "2027-06-30")

      expect(err.strip).to eq("No member of the ward is named Example, Jan. Use `edify members search` to see how " \
                              "the name is recorded.")
    end

    it "names --until in Edify's refusal of a date" do
      stub_request(:post, pause_url).to_return(refusal(422, "invalid_request", "paused_until must be after today."))

      _out, err, _status = run_cli("members", "pause", "Example, Jane", "--until", "2020-01-01")

      expect(err.strip).to eq("--until must be after today.")
    end

    it "explains a read-only token" do
      stub_request(:post, pause_url).to_return(refusal(403, "insufficient_scope", "This token can only read."))

      _out, err, _status = run_cli("members", "resume", "Example, Jane")

      expect(err).to include("This API token can only read")
    end
  end
end
