RSpec.describe Edify::Commands::Hymns do
  let(:url) { "https://edify.example.org" }
  let(:endpoint) { "#{url}/api/v1/hymns" }
  let(:body) do
    {
      query: "angel", limit: 50,
      hymns: [
        { number: 13, title: "An Angel from on High", song_title: "An Angel from on High #13",
          last_sung: "2026-11-22" },
        { number: 328, title: "An Angel from on High", song_title: "An Angel from on High #328", last_sung: nil },
      ]
    }
  end

  before { Edify::Config.new.save(url: url, token: "edify_good") }

  describe "hymns search" do
    it "joins the words into one query and prints each hymn's number, title and when it was last sung" do
      stub_request(:get, "#{endpoint}?q=angel").with(headers: { "Authorization" => "Bearer edify_good" })
                                               .to_return(status: 200, body: body.to_json)

      out, err, status = run_cli("hymns", "search", "angel")

      expect([status, err]).to eq([0, ""])
      expect(out).to eq(<<~TABLE)
        NUMBER  TITLE                  LAST_SUNG
        13      An Angel from on High  2026-11-22
        328     An Angel from on High  never
      TABLE
    end

    it "sends several words as one query" do
      stub_request(:get, "#{endpoint}?q=firm+foundation").to_return(status: 200, body: body.to_json)

      _out, _err, status = run_cli("hymns", "search", "firm", "foundation")

      expect(status).to eq(0)
    end

    it "lists the hymnbook when given no words, passing --limit through" do
      stub_request(:get, "#{endpoint}?limit=400").to_return(status: 200, body: body.merge(query: nil).to_json)

      out, _err, status = run_cli("hymns", "search", "--limit", "400")

      expect(status).to eq(0)
      expect(out).to include("328     An Angel from on High")
    end

    it "says when nothing matches" do
      stub_request(:get, "#{endpoint}?q=zzz").to_return(status: 200, body: { query: "zzz", limit: 50, hymns: [] }.to_json)

      out, _err, status = run_cli("hymns", "search", "zzz")

      expect([out, status]).to eq(["No hymns match \"zzz\".\n", 0])
    end

    it "prints the API's JSON with --json" do
      stub_request(:get, "#{endpoint}?q=angel").to_return(status: 200, body: body.to_json)

      out, _err, status = run_cli("hymns", "search", "angel", "--json")

      expect(status).to eq(0)
      expect(JSON.parse(out)).to eq(JSON.parse(body.to_json))
    end

    it "shows the API's message for a bad request" do
      stub_request(:get, "#{endpoint}?q=angel&limit=0").to_return(
        status: 422, body: { error: { code: "invalid_request", message: "limit must be a whole number of at least 1." } }.to_json
      )

      _out, err, status = run_cli("hymns", "search", "angel", "--limit", "0")

      expect([err.strip, status]).to eq(["limit must be a whole number of at least 1.", 1])
    end
  end
end
