# frozen_string_literal: true

module RbMuJoCoGymAI
  # Środowisko w stylu Gymnasium.
  #
  # * <tt>reset(seed: nil, options: nil)</tt> zwraca [obserwacja, info],
  # * <tt>step(akcja)</tt> zwraca [obserwacja, nagroda, terminated, truncated, info].
  #
  # Obserwacja jest tensorem float64 albo Hash z takimi tensorami. Akcja jest tensorem albo tablicą liczb.
  class Env
    attr_reader :action_space, :observation_space
    # Opis z rejestru, gdy środowisko utworzyła metoda RbMuJoCoGymAI.make.
    attr_accessor :spec

    # Generator liczb losowych środowiska, ustalany przez reset(seed: ...).
    def np_random = @np_random ||= Generator.new

    def reset(seed: nil, options: nil) # rubocop:disable Lint/UnusedMethodArgument
      @np_random = Generator.new(seed) if seed
      nil
    end

    def step(_action) = raise(NotImplementedError, "#{self.class}#step")

    # Zwalnia pamięć symulacji. Można wywołać wielokrotnie.
    def close; end

    # Tryb obrazu z make; nil, gdy środowisko nie rysuje.
    def render_mode = nil

    # Obraz bieżącego stanu. Środowiska z symulacją dostają tę metodę z modułu Rendering::Renderable.
    def render(*) = raise(NotImplementedError, "#{self.class}#render")

    # Środowisko bez nakładek.
    def unwrapped = self

    # Krótki opis z identyfikatorem środowiska.
    def inspect = "#<#{self.class}#{" #{spec.id}" if spec}>"

    private

    # Akcja jako tablica Float o rozmiarze przestrzeni akcji.
    def action_values(action)
      values = Tensors.floats(action)
      return values if values.size == action_space.low.size

      raise ArgumentError, "Action needs #{action_space.low.size} values, got #{values.size}"
    end
  end
end
