# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Obserwacja jednego agenta: ustalona raz lista miejsc w stanie symulacji, z których pochodzą kolejne liczby.
    #
    # @private
    class AgentObservation
      # Liczba wartości na jedną część ciała.
      BODY_SIZES = { cinert: 10, cvel: 6, cfrc_ext: 6 }.freeze

      # groups: elementy w kolejnych odległościach od agenta, local_categories: co agent widzi w każdej z nich.
      def initialize(env, groups, local_categories, globals, global_categories)
        @env = env
        @sizes = Hash.new { |sizes, category| sizes[category] = env.category_values(category).size }
        seen = {}
        local = groups.zip(local_categories).flat_map do |nodes, categories|
          nodes.flat_map { |node| categories.filter_map { |category| term(node, category, seen) } }
        end
        seen = {}
        shared = global_categories.flat_map { |category| globals.filter_map { |node| term(node, category, seen) } }
        @terms = (local + shared).freeze
      end

      # values: Hash z wielkościami odczytanymi już w tym kroku, wspólny dla wszystkich agentów.
      def read(values)
        @terms.flat_map do |category, source|
          next source.call(@env.simulation) if source.is_a?(Proc)

          (values[category] ||= @env.category_values(category)).values_at(*source)
        end
      end

      # Pary [kategoria, indeks] kolejnych liczb albo nil, gdy część z nich jest obliczana.
      def addresses
        return if @terms.any? { |_category, source| source.is_a?(Proc) }

        @terms.flat_map { |category, source| source.map { |index| [category, index] } }
      end

      private

      def term(node, category, seen)
        source = node.sources[category]
        source = bodies(node, category, seen) if source.nil? && BODY_SIZES.key?(category)
        return if source.nil?
        return [category, source] if source.is_a?(Proc)

        [category, source.map { |index| index.negative? ? index + @sizes[category] : index }]
      end

      # Każda część ciała trafia do obserwacji raz, choć stykają się w niej różne stawy.
      def bodies(node, category, seen)
        size = BODY_SIZES.fetch(category)
        fresh = node.bodies - seen.fetch(category, [])
        seen[category] = seen.fetch(category, []) + fresh
        fresh.flat_map { |body| [*(body * size)...((body + 1) * size)] }
      end
    end
  end
end
