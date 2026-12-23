# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Mapy labiryntów. Każda litera to jedno pole:
    # 1 ściana, 0 wolne pole, r możliwy start, g możliwy cel, c start albo cel.
    module Maps
      # Zamienia rysunek mapy na tablicę wierszy z polami.
      def self.parse(drawing) = drawing.split.map { |row| row.chars.freeze }.freeze

      # Korytarz w kształcie litery U.
      U_MAZE = parse(<<~MAP)
        11111
        10001
        11101
        10001
        11111
      MAP

      # Pusta sala.
      OPEN = parse(<<~MAP)
        1111111
        1000001
        1000001
        1000001
        1111111
      MAP

      # Pusta sala: jeden start, wiele celów.
      OPEN_DIVERSE_G = parse(<<~MAP)
        1111111
        1rgggg1
        1ggggg1
        1ggggg1
        1111111
      MAP

      # Pusta sala: wiele startów i celów.
      OPEN_DIVERSE_GR = parse(<<~MAP)
        1111111
        1ccccc1
        1ccccc1
        1ccccc1
        1111111
      MAP

      # Średni labirynt.
      MEDIUM_MAZE = parse(<<~MAP)
        11111111
        10011001
        10010001
        11000111
        10010001
        10100101
        10001001
        11111111
      MAP

      # Średni labirynt: jeden start, wiele celów.
      MEDIUM_MAZE_DIVERSE_G = parse(<<~MAP)
        11111111
        1r011001
        100100g1
        11000111
        10010001
        1g100101
        10001g01
        11111111
      MAP

      # Średni labirynt: wiele startów i celów.
      MEDIUM_MAZE_DIVERSE_GR = parse(<<~MAP)
        11111111
        1c011001
        100100c1
        11000111
        10010001
        1c100101
        10001c01
        11111111
      MAP

      # Duży labirynt.
      LARGE_MAZE = parse(<<~MAP)
        111111111111
        100001000001
        101101010101
        100000010001
        101111011101
        100101000001
        110101010111
        100100010001
        111111111111
      MAP

      # Duży labirynt: jeden start, wiele celów.
      LARGE_MAZE_DIVERSE_G = parse(<<~MAP)
        111111111111
        1r0001g00001
        101101010101
        10000g0100g1
        101111011101
        10g101000001
        110101010111
        1001g0g10g01
        111111111111
      MAP

      # Duży labirynt: wiele startów i celów.
      LARGE_MAZE_DIVERSE_GR = parse(<<~MAP)
        111111111111
        1c0001c00001
        101101010101
        10000c0100c1
        101111011101
        10c101000001
        110101010111
        1001c0c10c01
        111111111111
      MAP
    end
  end
end
