# frozen_string_literal: true

require 'minitest/autorun'
require 'stringio'
require 'tempfile'
require_relative '../lib/ledger/cli'
require_relative '../lib/ledger/digest'

class LedgerTest < Minitest::Test
  CSV = "2026-01-05,rent,-900.00\n2026-01-31,sales,1200.50\n2026-02-01,sales,10.00\n"

  def ledger(*arguments, input: CSV)
    out = StringIO.new
    err = StringIO.new
    [Ledger::CLI.new(arguments, out:, err:, input: StringIO.new(input)).run, out.string, err.string]
  end

  def test_report
    assert_equal [0, "rent: -900.00\nsales: 1210.50\n", ''], ledger('report', '-')
  end

  def test_account_filter
    assert_equal [0, "rent: -900.00\n", ''], ledger('report', '-', '--account=rent')
  end

  def test_errors
    assert_equal [2, '', "ledger: unknown option: --nope\n"], ledger('report', '--nope', '-')
    assert_equal [2, '', "ledger: -:1: invalid entry\n"], ledger('report', '-', input: "2026-02-30,rent,1.00\n")
  end

  def test_digest
    assert_equal "Balances this week\n\nrent: -900.00\n", Ledger::Digest.body(CSV, 'rent')
  end

  def test_monthly_json_combines_files_and_stdin
    Tempfile.create('ledger') do |file|
      file.write("2025-12-31,early,1.00\n2026-01-01,sales,0.01\n2026-01-12,fees,-0.25\n2026-01-13,fees,0.25\n")
      file.flush
      expected = %({"since":"2026-01-01","until":"2026-01-31","balances":{"rent":-90000,"sales":120051}}\n)
      assert_equal [0, expected, ''], ledger('report', '--since', '2026-01-01', file.path,
                                            '--until=2026-01-31', '-', '--format', 'json')
    end
  end

  def test_open_ranges_and_empty_json
    assert_equal [0, %({"since":null,"until":null,"balances":{}}\n), ''],
                 ledger('report', '--format=json', '-', input: '')
    assert_equal [0, %({"since":"2026-02-01","until":null,"balances":{"sales":1000}}\n), ''],
                 ledger('report', '--format=json', '-', '--since=2026-02-01')
    assert_equal [0, %({"since":null,"until":"2026-01-05","balances":{"rent":-90000}}\n), ''],
                 ledger('report', '--until', '2026-01-05', '-', '--format=json')
  end

  def test_last_options_win_and_single_day_is_inclusive
    assert_equal [0, "sales: 1200.50\n", ''],
                 ledger('report', '--format=json', '--since=2026-02-01', '--until=2026-01-05', '-',
                        '--account', 'sales', '--since=2026-01-31', '--until', '2026-01-31', '--format=text')
  end

  def test_bad_report_options
    [%w[--since 2026-02-29], %w[--until=2026-1-01], %w[--since=20260101],
     %w[--until=2026-01-01x], %w[--since=2026-02-01 --until=2026-01-31],
     %w[--format csv], %w[--format=], %w[--since], %w[--until], %w[--format]].each do |options|
      status, out, err = ledger('report', '-', *options)
      assert_equal [2, ''], [status, out], options.inspect
      assert_match(/\Aledger: .+\n\z/, err)
    end
  end

  def test_excluded_rows_still_checked_before_json_output
    assert_equal [2, '', "ledger: -:4: invalid entry\n"],
                 ledger('report', '--account=sales', '--format=json', '--until=2026-01-31', '-',
                        input: CSV + "2026-02-01,rent,bad\n")
  end
end
