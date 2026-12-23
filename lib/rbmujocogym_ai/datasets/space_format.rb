# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Przestrzenie i opis środowiska w zapisie JSON używanym przez Minari.
    #
    # @private
    module SpaceFormat
      module_function

      def dump(space) = JSON.generate(describe(space), allow_nan: true)
      def load(text) = build(JSON.parse(text, allow_nan: true))

      def describe(space)
        if space.is_a?(Spaces::Dict)
          return { type: 'Dict', subspaces: space.spaces.to_h { |key, item| [key.to_s, describe(item)] } }
        end

        low, high = [space.low, space.high].map { |bound| nest(bound, space.shape) }
        { type: 'Box', dtype: space.dtype.to_s, shape: space.shape, low: low, high: high }
      end

      # Klucze pierwszego poziomu są symbolami, a głębsze (zadania kuchni) napisami, tak jak w środowiskach gema.
      def build(description, nested: false)
        case description['type']
        when 'Dict'
          items = description['subspaces'].map do |key, item|
            [nested ? key : key.to_sym, build(item, nested: true)]
          end
          Spaces::Dict.new(items.to_h)
        when 'Box'
          Spaces::Box.new(description['low'], description['high'], shape: description['shape'],
                                                                   dtype: description['dtype'].to_sym)
        else raise FormatError, "Unsupported space #{description['type']}, expected Box or Dict"
        end
      end

      def nest(values, shape) = shape.drop(1).reverse.inject(values) { |items, size| items.each_slice(size).to_a }

      # Opis środowiska jako EnvSpec z Gymnasium. Klasy środowisk mają w Pythonie inne nazwy, dlatego entry_point
      # jest pusty.
      def dump_spec(spec)
        kwargs = spec.kwargs.to_h { |key, value| [key, dump_option(key, value)] }
        JSON.generate({ id: spec.id, entry_point: nil, reward_threshold: nil, nondeterministic: false,
                        max_episode_steps: spec.max_episode_steps, order_enforce: true, disable_env_checker: false,
                        kwargs: kwargs, additional_wrappers: [], vector_entry_point: nil }, allow_nan: true)
      end

      def dump_option(key, value)
        return [value.begin, value.end] if value.is_a?(Range)
        return value unless key == :maze_map

        # Ściany i puste pola są w Pythonie liczbami.
        value.map { |row| row.map { |cell| %w[0 1].include?(cell) ? cell.to_i : cell } }
      end

      # Zakresy zdrowego stanu robotów kroczących są w Pythonie parami liczb, a w gemie obiektami Range.
      def load_spec(text)
        description = JSON.parse(text, allow_nan: true)
        kwargs = (description['kwargs'] || {}).to_h do |key, value|
          [key.to_sym, key.end_with?('_range') && value.is_a?(Array) ? (value.first..value.last) : value]
        end
        EnvSpec.new(id: description.fetch('id'), max_episode_steps: description['max_episode_steps'], kwargs: kwargs)
      end
    end
    private_constant :SpaceFormat
  end
end
