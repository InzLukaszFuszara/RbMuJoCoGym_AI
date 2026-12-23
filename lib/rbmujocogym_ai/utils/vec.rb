# frozen_string_literal: true

module RbMuJoCoGymAI
  # Działania na krótkich wektorach zapisanych jako tablice Ruby. Dla kilku liczb są szybsze od tensorów.
  #
  # @private
  module Vec
    module_function

    def add(first, second) = first.zip(second).map { |a, b| a + b }
    def sub(first, second) = first.zip(second).map { |a, b| a - b }
    def mul(first, second) = first.zip(second).map { |a, b| a * b }
    def scale(vector, factor) = vector.map { |value| value * factor }
    def dot(first, second) = first.zip(second).sum(0.0) { |a, b| a * b }
    def norm(vector) = Math.sqrt(dot(vector, vector))
    def distance(first, second) = norm(sub(first, second))
    def clip(vector, low, high) = vector.map { |value| value.clamp(low, high) }

    # Elementy o podanych indeksach: zakresie, także bez końca, albo tablicy.
    def pick(vector, indices) = indices.is_a?(Range) ? vector[indices] : vector.values_at(*indices)

    def normalize(vector)
      length = norm(vector)
      vector.map { |value| value / length }
    end
  end
end
