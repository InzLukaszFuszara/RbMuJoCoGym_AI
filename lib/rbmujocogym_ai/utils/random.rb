# frozen_string_literal: true

module RbMuJoCoGymAI
  # Generator liczb losowych zgodny z numpy.random.Generator(PCG64), którego używa Gymnasium.
  # To samo ziarno daje te same położenia początkowe i cele, co w Pythonie.
  class Generator
    MASK32 = (1 << 32) - 1
    MASK64 = (1 << 64) - 1
    MASK128 = (1 << 128) - 1
    MULTIPLIER = 0x2360ED051FC65DA44385DF649FCCF645
    private_constant :MASK32, :MASK64, :MASK128, :MULTIPLIER

    attr_reader :seed

    def initialize(seed = nil)
      @seed = seed || ::Random.new_seed
      raise ArgumentError, "Seed must be a non-negative integer, got #{seed.inspect}" unless valid_seed?(@seed)

      words = SeedSequence.new(@seed).generate_state(8)
      state, increment = words.each_slice(4).map { |a, b, c, d| (b << 96) | (a << 64) | (d << 32) | c }
      @increment = ((increment << 1) | 1) & MASK128
      @state = ((((@increment + state) & MASK128) * MULTIPLIER) + @increment) & MASK128
      @half = nil
    end

    # Liczba z przedziału [low, high) albo tablica size liczb. Granice mogą być tablicami.
    def uniform(low = 0.0, high = 1.0, size: nil)
      return low.zip(high).map { |from, to| uniform(from, to) } if low.is_a?(Array)
      return Array.new(size) { uniform(low, high) } if size

      low + ((high - low) * next_double)
    end

    # Liczby z rozkładu normalnego: jedna albo Array o rozmiarze `size`.
    def normal(loc = 0.0, scale = 1.0, size: nil)
      return Array.new(size) { normal(loc, scale) } if size

      loc + (scale * standard_normal)
    end

    # Liczba całkowita z przedziału [low, high); z jednym argumentem [0, low).
    def integers(low, high = nil)
      unless high
        high = low
        low = 0
      end
      range = high - low - 1
      raise ArgumentError, "Empty range: #{low}...#{high}" if range.negative?
      raise ArgumentError, "Range wider than 32 bits: #{low}...#{high}" if range >= MASK32

      range.zero? ? low : low + bounded(range + 1)
    end

    # Losowy element tablicy.
    def choice(items) = items[integers(items.size)]

    private

    def valid_seed?(value) = value.is_a?(Integer) && !value.negative?

    def next_uint64
      @state = ((@state * MULTIPLIER) + @increment) & MASK128
      value = (@state >> 64) ^ (@state & MASK64)
      rotation = @state >> 122
      ((value >> rotation) | (value << (64 - rotation))) & MASK64
    end

    # Każda liczba 64-bitowa wystarcza na dwie 32-bitowe, najpierw młodsza połowa.
    def next_uint32
      if @half
        value = @half
        @half = nil
        return value
      end
      value = next_uint64
      @half = value >> 32
      value & MASK32
    end

    def next_double = (next_uint64 >> 11) * (1.0 / (1 << 53))

    # Metoda Lemire'a: bez dzielenia i bez odchylenia rozkładu.
    def bounded(count)
      product = next_uint32 * count
      if (product & MASK32) < count
        threshold = (MASK32 + 1 - count) % count
        product = next_uint32 * count while (product & MASK32) < threshold
      end
      product >> 32
    end

    def standard_normal
      thresholds, widths, densities = Ziggurat.tables
      loop do
        bits = next_uint64
        layer = bits & 0xff
        magnitude = (bits >> 9) & 0x000fffffffffffff
        value = magnitude * widths[layer]
        value = -value if bits[8] == 1
        return value if magnitude < thresholds[layer]
        return normal_tail(magnitude) if layer.zero?

        height = ((densities[layer - 1] - densities[layer]) * next_double) + densities[layer]
        return value if height < Math.exp(-0.5 * value * value)
      end
    end

    def normal_tail(magnitude)
      loop do
        x = -log1p(-next_double) / Ziggurat::RADIUS
        y = -log1p(-next_double)
        next unless y + y > x * x

        return magnitude[8] == 1 ? -(Ziggurat::RADIUS + x) : Ziggurat::RADIUS + x
      end
    end

    # log(1 + x) bez utraty dokładności dla małych x. Math.log1p jest dopiero w nowszych wersjach Ruby.
    def log1p(value)
      shifted = 1.0 + value
      (shifted - 1.0).zero? ? value : Math.log(shifted) * (value / (shifted - 1.0))
    end

    # Rozprowadza ziarno na stan generatora jak numpy.random.SeedSequence.
    class SeedSequence
      POOL_SIZE = 4
      INIT_A = 0x43b0d7e5
      MULT_A = 0x931e8875
      INIT_B = 0x8b51f9dd
      MULT_B = 0x58f38ded
      MIX_X = 0xca01f9dd
      MIX_Y = 0x4973f715
      private_constant :POOL_SIZE, :INIT_A, :MULT_A, :INIT_B, :MULT_B, :MIX_X, :MIX_Y

      def initialize(entropy)
        words = [entropy & MASK32]
        words << (entropy & MASK32) while (entropy >>= 32).positive?
        @constant = INIT_A
        @pool = Array.new(POOL_SIZE) { |i| hash_word(words[i] || 0) }
        mix_pool
        words.drop(POOL_SIZE).each do |word|
          POOL_SIZE.times { |i| @pool[i] = mix(@pool[i], hash_word(word)) }
        end
      end

      # Tablica count słów 32-bitowych.
      def generate_state(count)
        constant = INIT_B
        Array.new(count) do |index|
          value = @pool[index % POOL_SIZE] ^ constant
          constant = (constant * MULT_B) & MASK32
          fold((value * constant) & MASK32)
        end
      end

      private

      def mix_pool
        POOL_SIZE.times do |source|
          POOL_SIZE.times do |target|
            @pool[target] = mix(@pool[target], hash_word(@pool[source])) unless source == target
          end
        end
      end

      def hash_word(value)
        value ^= @constant
        @constant = (@constant * MULT_A) & MASK32
        fold((value * @constant) & MASK32)
      end

      def mix(first, second) = fold(((MIX_X * first) - (MIX_Y * second)) & MASK32)
      def fold(value) = value ^ (value >> 16)
    end
  end
end
