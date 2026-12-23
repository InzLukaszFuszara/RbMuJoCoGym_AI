# frozen_string_literal: true

module RbMuJoCoGymAI
  # Tablice metody ziggurat dla rozkładu normalnego (Marsaglia i Tsang, 256 warstw), takie jak w NumPy.
  #
  # @private
  module Ziggurat
    RADIUS = 3.6541528853610087963519472518
    AREA = (RADIUS * Math.exp(-0.5 * RADIUS * RADIUS)) + (Math.sqrt(Math::PI / 2) * Math.erfc(RADIUS / Math.sqrt(2)))
    SCALE = 2.0**52

    module_function

    # Trzy tablice: progi (ki), szerokości (wi) i wartości gęstości (fi).
    def tables
      @tables ||= build.map(&:freeze).freeze
    end

    def build
      edges = layer_edges
      base = AREA / density(RADIUS)
      thresholds = Array.new(256) { |i| i.zero? ? RADIUS / base : inner_ratio(edges, i) }
      [thresholds.map { |ratio| (ratio * SCALE).to_i },
       Array.new(256) { |i| (i.zero? ? base : edges[i]) / SCALE },
       Array.new(256) { |i| i.zero? ? 1.0 : density(edges[i]) }]
    end
    private_class_method :build

    # Prawe krawędzie warstw; ostatnia leży w punkcie RADIUS.
    def layer_edges
      edges = Array.new(256, 0.0)
      edges[255] = RADIUS
      254.downto(1) { |i| edges[i] = Math.sqrt(-2.0 * Math.log((AREA / edges[i + 1]) + density(edges[i + 1]))) }
      edges
    end
    private_class_method :layer_edges

    def inner_ratio(edges, index) = index == 1 ? 0.0 : edges[index - 1] / edges[index]
    private_class_method :inner_ratio

    def density(value) = Math.exp(-0.5 * value * value)
    private_class_method :density
  end
end
