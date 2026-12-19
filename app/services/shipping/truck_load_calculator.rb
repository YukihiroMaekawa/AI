# frozen_string_literal: true

# トラック積載量に収まる梱包サイズ別の最大箱数を計算する。
class Shipping::TruckLoadCalculator
  def self.call(capacity:, packaging_sizes:)
    new(capacity:, packaging_sizes:).call
  end

  def initialize(capacity:, packaging_sizes:)
    @capacity = BigDecimal(capacity.to_s).floor
    @packaging_sizes = packaging_sizes.uniq.sort.reverse
  end

  def call
    return {} if @packaging_sizes.empty?
    return @packaging_sizes.index_with { 0 } if @capacity <= 0

    largest = @packaging_sizes.first
    smaller_sizes = @packaging_sizes.drop(1)
    base_capacity = [ @capacity, largest * largest ].min
    combinations = Array.new(base_capacity + 1)
    combinations[0] = Array.new(smaller_sizes.size, 0)

    1.upto(base_capacity) do |space|
      candidates = smaller_sizes.each_with_index.filter_map do |size, index|
        previous = combinations[space - size] if space >= size
        next unless previous

        previous.dup.tap { |counts| counts[index] += 1 }
      end
      combinations[space] = candidates.max { |left, right| left <=> right }
    end

    best_used = 0
    best_counts = Array.new(@packaging_sizes.size, 0)
    combinations.each_with_index do |counts, used|
      next unless counts

      total = used + ((@capacity - used) / largest) * largest
      candidate = [ (total - used) / largest, *counts ]
      next if total < best_used || (total == best_used && (candidate <=> best_counts) <= 0)

      best_used = total
      best_counts = candidate
    end
    @packaging_sizes.zip(best_counts).to_h
  end
end
