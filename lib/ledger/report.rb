# frozen_string_literal: true

module Ledger
  # Balances per account, sorted by name.
  class Report
    def initialize(entries, account = nil, start_date: nil, end_date: nil)
      @entries = entries
      @account = account
      @since = start_date
      @until = end_date
    end

    def balances
      totals = @entries.each_with_object(Hash.new(0)) do |entry, sums|
        next if @account && entry.account != @account
        next if @since && entry.date < @since
        next if @until && entry.date > @until

        sums[entry.account] += entry.cents
      end
      totals.reject { |_account, cents| cents.zero? }.sort.to_h
    end

    def to_text
      balances.map { |account, cents| "#{account}: #{money(cents)}\n" }.join
    end

    private

    def money(cents)
      format('%<sign>s%<units>d.%<rest>02d', sign: cents.negative? ? '-' : '', units: cents.abs / 100, rest: cents.abs % 100)
    end
  end
end
