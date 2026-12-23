# frozen_string_literal: true

require 'json'
require 'minitest/autorun'

require 'rbmujocogym_ai'

RbTorchAI.set_num_threads(1)
# Wzorce obrazów powstały z OSMesa, a biblioteki OpenGL nie można zmienić w trakcie działania procesu.
ENV['MUJOCO_GL'] = 'osmesa'

# Wspólna klasa testów.
class GymTest < Minitest::Test
  Gym = RbMuJoCoGymAI
  Envs = Gym::Envs

  # Tworzy środowisko i zamyka je po bloku.
  def with_env(id, **options)
    env = Gym.make(id, **options)
    yield env
  ensure
    env&.close
  end

  def floats(value) = Gym::Tensors.floats(value)

  # Tablica Ruby o kształcie tensora.
  def list(tensor)
    values = floats(tensor)
    values = values.map(&:positive?) if tensor.dtype == :bool
    tensor.sizes.drop(1).reverse.inject(values) { |items, size| items.each_slice(size).to_a }
  end

  def assert_close(expected, actual, message = nil, tolerance: 1e-9)
    expected = floats(expected)
    actual = floats(actual)
    assert_equal expected.size, actual.size, message
    expected.zip(actual) { |first, second| assert_in_delta first, second, tolerance, message }
  end
end

# Wyniki oryginału zapisane przez tools/gymnasium_robotics_reference.py.
module Reference
  DATA = JSON.parse(File.read(File.join(__dir__, 'fixtures', 'gymnasium_robotics.json')))

  # Te same akcje, które wykonał skrypt w Pythonie.
  def self.action(step, size) = Array.new(size) { |index| 0.9 * Math.sin((0.7 * step) + (1.3 * index) + 0.5) }
end
