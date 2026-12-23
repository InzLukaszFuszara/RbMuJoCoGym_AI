# frozen_string_literal: true

module RbMuJoCoGymAI
  # Przestrzenie akcji i obserwacji.
  module Spaces
    # Wspólna część przestrzeni: własny generator liczb losowych.
    class Space
      # Ustawia ziarno losowania i je zwraca.
      def seed(value)
        @np_random = Generator.new(value)
        value
      end

      # Generator tej przestrzeni, zgodny z `numpy.random.default_rng`.
      def np_random = @np_random ||= Generator.new
    end

    # Tablica liczb o zadanym kształcie i granicach. Granica może być liczbą albo tablicą.
    class Box < Space
      attr_reader :low, :high, :shape, :dtype

      def initialize(low, high, shape: nil, dtype: :float64)
        super()
        @shape = shape || [[low, high].find { |bound| bound.is_a?(Array) }&.size || 1]
        size = @shape.reduce(1, :*)
        @low, @high = [low, high].map { |bound| expand(bound, size) }
        @dtype = dtype
      end

      # Losuje tensor. Strona bez granicy jest losowana z rozkładu wykładniczego, a brak obu z normalnego.
      def sample
        values = low.zip(high).map { |from, to| draw(from, to) }
        Tensors.vector(values, dtype).reshape(shape)
      end

      def contains?(value)
        matches = value.is_a?(RbTorchAI::Tensor) ? value.sizes == shape : Array(value).flatten.size == low.size
        return false unless matches

        Tensors.floats(value).zip(low, high).all? { |item, from, to| item.between?(from, to) }
      end

      # Tensor sprowadzony do granic przestrzeni.
      def clip(value)
        limited = Tensors.floats(value).zip(low, high).map { |item, from, to| item.clamp(from, to) }
        Tensors.vector(limited, dtype).reshape(shape)
      end

      def bounded? = (low + high).all?(&:finite?)

      # Równe są przestrzenie o tych samych granicach, kształcie i typie.
      def ==(other)
        other.is_a?(Box) && [low, high, shape, dtype] == [other.low, other.high, other.shape, other.dtype]
      end

      # Krótki opis z granicami, kształtem i typem.
      def inspect = "Box(#{low.min}, #{high.max}, #{shape.inspect}, #{dtype})"

      private

      def expand(bound, size)
        values = bound.is_a?(Array) ? bound.flatten.map(&:to_f) : Array.new(size, bound.to_f)
        raise ArgumentError, "Expected #{size} bounds, got #{values.size}" unless values.size == size

        values.freeze
      end

      # Rozkład zależy od granic tak jak w gymnasium.spaces.Box.
      def draw(from, to)
        return np_random.uniform(from, to) if from.finite? && to.finite?
        return np_random.normal unless from.finite? || to.finite?

        offset = -Math.log(1.0 - np_random.uniform)
        from.finite? ? from + offset : to - offset
      end
    end

    # Nazwane przestrzenie. Klucze są symbolami albo napisami.
    class Dict < Space
      attr_reader :spaces

      def initialize(spaces)
        super()
        @spaces = spaces.freeze
      end

      # Przestrzeń pod kluczem. Nieznany klucz to KeyError.
      def [](key) = spaces.fetch(key)
      def key?(key) = spaces.key?(key)

      # Klucze obserwacji.
      def keys = spaces.keys

      # Losuje Hash tensorów.
      def sample = spaces.transform_values(&:sample)

      # Ustawia ziarno, z którego każda składowa dostaje własne.
      def seed(value)
        generator = Generator.new(value)
        spaces.each_value { |space| space.seed(generator.integers(2**31)) }
        value
      end

      def contains?(value)
        value.is_a?(Hash) && value.keys.sort_by(&:to_s) == keys.sort_by(&:to_s) &&
          spaces.all? { |key, space| space.contains?(value[key]) }
      end

      # Równe są przestrzenie o równych składowych.
      def ==(other) = other.is_a?(Dict) && spaces == other.spaces

      # Krótki opis wszystkich składowych.
      def inspect = "Dict(#{spaces.map { |key, space| "#{key}: #{space.inspect}" }.join(', ')})"
    end
  end
end
