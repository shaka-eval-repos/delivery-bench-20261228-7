# frozen_string_literal: true

require 'json'
require_relative 'parser'
require_relative 'report'

module Ledger
  # Runs `ledger`. See docs/cli.md for the contract.
  class CLI
    USAGE = <<~TEXT
      Usage: ledger report [--account NAME] [--since DATE] [--until DATE] [--format text|json] FILE...

        --account NAME       Report only this account.
        --since DATE         Include entries on or after DATE (YYYY-MM-DD).
        --until DATE         Include entries on or before DATE (YYYY-MM-DD).
        --format text|json   Choose text (default) or JSON.
    TEXT

    def initialize(arguments, out: $stdout, err: $stderr, input: $stdin)
      @arguments = arguments.dup
      @out = out
      @err = err
      @input = input
      @files = []
    end

    def run
      return help if @arguments.include?('--help')

      command = @arguments.shift
      raise Error, "unknown command: #{command}" unless command == 'report'

      parse_options
      raise Error, 'no files given' if @files.empty?

      report = Report.new(entries, @account, start_date: @since, end_date: @until)
      if @format == 'json'
        @out.puts JSON.generate(since: @since&.iso8601, until: @until&.iso8601, balances: report.balances)
      else
        @out.print report.to_text
      end
      0
    rescue Error => e
      @err.puts "ledger: #{e.message}"
      2
    end

    private

    def help
      @out.print USAGE
      0
    end

    def parse_options
      options = {}
      until @arguments.empty?
        argument = @arguments.shift
        name, value = argument.split('=', 2)
        case name
        when '--account', '--since', '--until', '--format'
          value ||= @arguments.shift
          raise Error, "#{name} needs a value" if value.nil? || value.empty? || value.start_with?('--')

          options[name] = value
        when /\A--/ then raise Error, "unknown option: #{name}"
        else @files << argument
        end
      end

      @account = options['--account']
      @format = options.fetch('--format', 'text')
      raise Error, 'expected --format text or json' unless %w[text json].include?(@format)

      @since = date_option(options, '--since')
      @until = date_option(options, '--until')
      raise Error, '--until precedes --since' if @since && @until && @until < @since
    end

    def date_option(options, name)
      return unless options.key?(name)

      Parser.parse_date(options[name]) || raise(Error, "invalid date for #{name}")
    end

    def entries
      @files.flat_map { |file| Parser.parse(read(file), file) }
    end

    def read(file)
      file == '-' ? @input.read : File.read(file)
    rescue SystemCallError
      raise Error, "cannot read #{file}"
    end
  end
end
