# frozen_string_literal: true

require 'date'

module Ledger
  class Error < StandardError; end

  Entry = Struct.new(:date, :account, :cents)

  # Reads `YYYY-MM-DD,ACCOUNT,AMOUNT` lines.
  class Parser
    DATE = /\A\d{4}-\d{2}-\d{2}\z/
    LINE = /\A([^,]+),([^,]+),(-?)(\d+)\.(\d{2})\z/

    def self.parse(text, name)
      text.each_line(chomp: true).with_index(1).filter_map do |line, number|
        next if line.strip.empty? || line.start_with?('#')

        entry(line) || raise(Error, "#{name}:#{number}: invalid entry")
      end
    end

    def self.parse_date(value)
      Date.iso8601(value) if DATE.match?(value)
    rescue Date::Error
      nil
    end

    def self.entry(line)
      match = LINE.match(line) or return
      date = parse_date(match[1]) or return
      cents = (match[4].to_i * 100) + match[5].to_i
      Entry.new(date, match[2], match[3] == '-' ? -cents : cents)
    end
  end
end
