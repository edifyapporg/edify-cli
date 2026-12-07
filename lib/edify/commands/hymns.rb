module Edify
  module Commands
    class Hymns < Thor
      include Helpers

      def self.exit_on_failure?
        true
      end

      desc "search [WORDS...]", "Find hymns by number or title"
      long_desc <<~DESC
        Looks up hymns in the hymnbook, in number order. A hymn number (2, or "#2" in quotes) finds that hymn. Words
        find the hymns whose title has each of them, or a word starting with it, in any order and ignoring case and
        punctuation, so `edify hymns search firm found` finds "How Firm a Foundation". A title as Edify stores it,
        ending in its number, finds that hymn. With no words, lists the hymnbook; `--limit 1000` lists all of it. Some
        titles have more than one number, so check the number before using it in `edify songs set`. LAST_SUNG is the
        date of your unit's last meeting, up to today, that sang the hymn, not counting prelude or postlude.
      DESC
      option :limit, type: :numeric, desc: "Most hymns to list (at least 1, default 50)"
      option :json, type: :boolean, default: false, desc: "Print the API's JSON instead of a table"
      def search(*words)
        query = words.join(" ").strip
        body = api_get("hymns", q: (query unless query.empty?), limit: options[:limit])
        return print_json(body) if options[:json]

        hymns = body.fetch("hymns")
        return say(body["query"] ? "No hymns match \"#{body['query']}\"." : "No hymns found.") if hymns.empty?

        rows = hymns.map { |h| [h["number"], h["title"], h["last_sung"] || "never"] }
        say Table.render(%w[NUMBER TITLE LAST_SUNG], rows)
      end
    end
  end
end
