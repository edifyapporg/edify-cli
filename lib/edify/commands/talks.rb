module Edify
  module Commands
    class Talks < Thor
      include Writes

      FORBIDDEN = "Listing talks needs a bishopric or clerk role in Edify, " \
                  "the same roles that see the Talks page.".freeze
      WRITE_FORBIDDEN = "Changing talks needs a bishopric or clerk role in Edify.".freeze
      # Long topics are cut short in the table; --json always has the whole topic.
      TOPIC_WIDTH = 50

      def self.exit_on_failure?
        true
      end

      desc "list", "List talks, newest first"
      long_desc <<~DESC
        Lists your unit's sacrament meeting talks, newest first, with the meeting date, speaker, purpose and topic.
        Filters can be combined: --speaker (every word must appear in the speaker's name, recorded as "Last, First"),
        --purpose (part of the purpose, e.g. "missionary"), and --from and --to (meeting dates, YYYY-MM-DD).
      DESC
      option :speaker, desc: "Words from the speaker's name"
      option :purpose, desc: "Text the purpose contains, e.g. missionary"
      option :from, desc: "First meeting date, YYYY-MM-DD"
      option :to, desc: "Last meeting date, YYYY-MM-DD"
      option :limit, type: :numeric, desc: "Most talks to list (1-200, default 50)"
      option :json, type: :boolean, default: false, desc: "Print the API's JSON instead of a table"
      def list
        check_date!(:from, options[:from]) if options[:from]
        check_date!(:to, options[:to]) if options[:to]

        body = api_get("talks", speaker: options[:speaker], purpose: options[:purpose], from: options[:from],
                                to: options[:to], limit: options[:limit], messages: { "forbidden" => FORBIDDEN })
        return print_json(body) if options[:json]

        talks = body.fetch("talks")
        return say("No talks match.") if talks.empty?

        rows = talks.map { |t| [t["date"], t["speaker"], t["purpose"], shorten(t["topic"])] }
        say Table.render(%w[DATE SPEAKER PURPOSE TOPIC], rows)
      end

      desc "add", "Add a speaker to the end of a meeting's program (shows a preview unless --commit)"
      long_desc <<~DESC
        Adds a talk to the end of the program of your unit's meeting on --meeting (YYYY-MM-DD). The meeting must already
        exist; create it with `edify meetings create`. Adding a speaker who is already on the meeting changes nothing.
        The preview says when the name matches no member, or several.

        Without --commit, nothing is saved: the command shows what would change.
      DESC
      option :meeting, required: true, desc: "The meeting's date, YYYY-MM-DD"
      option :speaker, required: true, desc: 'The speaker\'s name, as "Last, First"'
      option :topic, desc: "The talk's topic"
      option :purpose, desc: "Why this speaker, if notable, e.g. Youth Speaker"
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def add
        check_date!(:meeting, options[:meeting])

        talk = { speaker: options[:speaker], topic: options[:topic], purpose: options[:purpose] }.compact
        print_write(talk_write(:post, "meetings/#{options[:meeting]}/talks", talk))
      end

      desc "update", "Change a talk's speaker, topic or purpose (shows a preview unless --commit)"
      long_desc <<~DESC
        Changes the talk in --position of the meeting on --meeting. --speaker must name the speaker now in that
        position, as `edify meetings show` lists it, so a stale view never changes the wrong talk; if someone else is
        there now, nothing changes and the command shows who is. Only the fields given change: --new-speaker replaces
        the speaker, and --topic or --purpose replace those (--topic "" empties the topic).

        Without --commit, nothing is saved: the command shows what would change.
      DESC
      option :meeting, required: true, desc: "The meeting's date, YYYY-MM-DD"
      option :position, required: true, type: :numeric, desc: "The talk's place in the program, from 1"
      option :speaker, required: true, desc: "The speaker now in that position"
      option :new_speaker, desc: "A replacement speaker"
      option :topic, desc: 'A new topic ("" to empty it)'
      option :purpose, desc: 'A new purpose ("" to empty it)'
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def update
        check_date!(:meeting, options[:meeting])
        check_position!(options[:position])
        fields = options.slice("new_speaker", "topic", "purpose")
        raise Thor::Error, "Give --new-speaker, --topic or --purpose to change." if fields.empty?

        print_write(talk_write(:patch, talk_path, { speaker: options[:speaker], **fields.transform_keys(&:to_sym) }))
      end

      desc "move", "Move a talk within its meeting or to another one (shows a preview unless --commit)"
      long_desc <<~DESC
        Moves the talk in --position of the meeting on --meeting. --speaker must name the speaker now in that position,
        as `edify meetings show` lists it, so a stale view never moves the wrong talk; if someone else is there now,
        nothing changes and the command shows who is.

        Within the meeting, --new-position is the talk's new place, and the talks in between shift one place. With
        --new-date, the talk moves with its speaker, topic and purpose to that date's meeting, at --new-position or at
        the end, and the talks left behind move up. That meeting must already exist, and a speaker who already has a
        talk there is refused. Moving a talk to where it already is changes nothing.

        Without --commit, nothing is saved: the command shows what would change and the meeting the talk ends up in.
      DESC
      option :meeting, required: true, desc: "The meeting's date, YYYY-MM-DD"
      option :position, required: true, type: :numeric, desc: "The talk's place in the program, from 1"
      option :speaker, required: true, desc: "The speaker now in that position"
      option :new_position, type: :numeric, desc: "The talk's new place in the program, from 1"
      option :new_date, desc: "Another meeting's date, YYYY-MM-DD, to move the talk to"
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def move
        check_date!(:meeting, options[:meeting])
        check_position!(options[:position])
        new_position, new_date = options.values_at(:new_position, :new_date)
        raise Thor::Error, "Give --new-position, --new-date or both." unless new_position || new_date

        check_position!(new_position, :new_position) if new_position
        check_date!(:new_date, new_date) if new_date
        body = { speaker: options[:speaker], new_position: new_position, new_date: new_date }.compact
        print_write(talk_write(:post, "#{talk_path}/move", body))
      end

      desc "remove", "Delete a talk from a meeting's program (shows a preview unless --commit)"
      long_desc <<~DESC
        Deletes the talk in --position of the meeting on --meeting; the talks after it move up one place. --speaker
        must name the speaker now in that position, so a stale view never deletes the wrong talk, and repeating the
        command never deletes a second one.

        Without --commit, nothing is deleted: the command shows what would change.
      DESC
      option :meeting, required: true, desc: "The meeting's date, YYYY-MM-DD"
      option :position, required: true, type: :numeric, desc: "The talk's place in the program, from 1"
      option :speaker, required: true, desc: "The speaker now in that position"
      option :commit, **COMMIT_OPTION
      option :json, **JSON_OPTION
      def remove
        check_date!(:meeting, options[:meeting])
        check_position!(options[:position])

        print_write(talk_write(:delete, talk_path, { speaker: options[:speaker] }))
      end

      private

      def talk_path
        "meetings/#{options[:meeting]}/talks/#{options[:position]}"
      end

      def talk_write(method, path, body)
        api_write(method, path, body, messages: { "forbidden" => WRITE_FORBIDDEN }, rewords: talk_rewords)
      end

      # Edify's refusals name the API's parameters, and its conflict message says to get the meeting again.
      def talk_rewords
        { /\Anew_position\b/ => "--new-position", /\Anew_speaker\b/ => "--new-speaker", /\Aspeaker\b/ => "--speaker",
          "Get the meeting again" => "Run `edify meetings show #{options[:meeting]}`" }
      end

      def shorten(text)
        return text if text.nil? || text.length <= TOPIC_WIDTH

        "#{text[0, TOPIC_WIDTH - 3].rstrip}..."
      end
    end
  end
end
