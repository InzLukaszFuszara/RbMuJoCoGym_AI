# frozen_string_literal: true

require 'tempfile'

module RbMuJoCoGymAI
  module Envs
    # Labirynt zbudowany z mapy: ściany w modelu MuJoCo oraz pola startu i celu we współrzędnych symulacji.
    class Maze
      # Ściana.
      WALL = '1'

      # Wolne pole.
      EMPTY = '0'

      # Pole startu (reset).
      START = 'r'

      # Pole celu (goal).
      GOAL = 'g'

      # Pole startu i celu (combined).
      BOTH = 'c'

      # Wszystkie dozwolone pola.
      CELLS = [WALL, EMPTY, START, GOAL, BOTH].freeze

      attr_reader :map, :scale, :height, :goal_locations, :reset_locations

      # map: wiersze z polami jak w Maps, także jako liczby 0 i 1. scale: bok pola w metrach.
      def initialize(map, scale:, height:)
        @map = map.map { |row| row.map(&:to_s) }
        raise ArgumentError, 'Maze rows must have equal lengths' if @map.map(&:size).uniq.size != 1

        unknown = @map.flatten.uniq - CELLS
        raise ArgumentError, "Unknown maze cells: #{unknown.join(', ')}" unless unknown.empty?

        @scale = scale
        @height = height
        find_locations
      end

      # Liczba wierszy.
      def rows = map.size

      # Liczba kolumn.
      def columns = map.first.size

      # Środek pola [wiersz, kolumna] jako [x, y].
      def cell_to_xy(cell)
        row, column = cell
        [((column + 0.5) * scale) - (columns / 2.0 * scale), (rows / 2.0 * scale) - ((row + 0.5) * scale)]
      end

      # Pole [wiersz, kolumna], w którym leży punkt [x, y].
      def xy_to_cell(point)
        [(((rows / 2.0 * scale) - point[1]) / scale).floor, ((point[0] + (columns / 2.0 * scale)) / scale).floor]
      end

      # Sprawdza, czy na polu może stać robot albo cel, i zwraca jego środek.
      def free_cell_to_xy(cell)
        row, column = cell
        inside = (0...rows).cover?(row) && (0...columns).cover?(column)
        raise ArgumentError, "Cell #{cell.inspect} is a wall or lies outside of the maze" if !inside || wall?(row,
                                                                                                              column)

        cell_to_xy(cell)
      end

      # Wysokość, na której rysowany jest cel.
      def target_height = height / 2.0 * scale

      # Wczytuje model robota z dodanymi ścianami i punktem celu. Blok dostaje ścieżkę pliku tymczasowego.
      def with_model(agent_path)
        xml = File.read(agent_path)
        raise ModelError, "#{agent_path} has no worldbody" unless xml.include?('</worldbody>')

        Tempfile.create(['maze', '.xml']) do |file|
          file.write(xml.sub('</worldbody>') { "#{elements.join("\n")}\n</worldbody>" })
          file.close
          yield file.path
        end
      end

      private

      def wall?(row, column) = map[row][column] == WALL

      def cells(kind)
        (0...rows).to_a.product((0...columns).to_a).select { |row, column| map[row][column] == kind }
      end

      # Mapa bez oznaczeń pozwala na start i cel na każdym wolnym polu.
      def find_locations
        both, goals, starts, empty = [BOTH, GOAL, START, EMPTY].map do |kind|
          cells(kind).map { |cell| cell_to_xy(cell) }
        end
        both = empty if (both + goals + starts).empty?
        goals = empty if goals.empty? && both.empty?
        starts = empty if starts.empty? && both.empty?
        @goal_locations = goals + both
        @reset_locations = starts + both
      end

      def elements
        size = [0.5 * scale, 0.5 * scale, target_height].join(' ')
        walls = cells(WALL).map do |row, column|
          position = [*cell_to_xy([row, column]), target_height].join(' ')
          <<~XML
            <geom name="block_#{row}_#{column}" pos="#{position}" size="#{size}" type="box" material=""
                  contype="1" conaffinity="1" rgba="0.7 0.5 0.3 1.0"/>
          XML
        end
        height = target_height
        walls << %(<site name="target" pos="0 0 #{height}" size="#{0.2 * scale}" rgba="1 0 0 0.7" type="sphere"/>)
      end
    end
  end
end
