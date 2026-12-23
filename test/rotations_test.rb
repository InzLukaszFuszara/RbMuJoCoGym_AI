# frozen_string_literal: true

require 'test_helper'

class RotationsTest < GymTest
  Rotations = RbMuJoCoGymAI::Rotations
  EXPECTED = Reference::DATA['rotations']

  %w[euler2mat euler2quat].each do |name|
    define_method(:"test_#{name}") { check(name, EXPECTED['euler'], 3) }
  end

  %w[quat2mat quat2euler].each do |name|
    define_method(:"test_#{name}") { check(name, EXPECTED['euler2quat'], 4) }
  end

  def test_mat2quat
    matrices = tensor(EXPECTED['quat2mat'], [-1, 3, 3])
    assert_close EXPECTED['mat2quat'], Rotations.mat2quat(matrices)
    assert_close EXPECTED['mat2quat'].first(4), Rotations.mat2quat(EXPECTED['quat2mat'].first(9).each_slice(3).to_a)
  end

  def test_products
    quats = tensor(EXPECTED['euler2quat'], [-1, 4])
    assert_close EXPECTED['quat_mul'], Rotations.quat_mul(quats, quats.flip([0]))
    eulers = tensor(EXPECTED['euler'], [-1, 3])
    assert_close EXPECTED['subtract_euler'], Rotations.subtract_euler(eulers, eulers.flip([0]))
    first = EXPECTED['euler2quat'].first(4)
    assert_close EXPECTED['quat_rot_vec'], Rotations.quat_rot_vec(first, [1.0, 2.0, 3.0])
    # Oryginał liczy slerp w float32.
    assert_close EXPECTED['slerp'], Rotations.quat_slerp(first, EXPECTED['euler2quat'][4, 4], 0.3), tolerance: 1e-6
  end

  def test_parallel_rotations
    assert_equal 24, Rotations.parallel_rotations.size
    assert_close EXPECTED['parallel'], Rotations.parallel_rotations
  end

  def test_axis_and_angle
    axis, angle = Rotations.quat2axisangle(Rotations.angle_axis2quat(0.7, [0.0, 0.0, 2.0]))
    assert_close [0.0, 0.0, 1.0], axis
    assert_in_delta 0.7, angle, 1e-12
    assert_equal 0.0, Rotations.quat2axisangle([1.0, 0.0, 0.0, 0.0]).last
  end

  def test_zero_quaternion_is_identity
    identity = [1, 0, 0, 0, 1, 0, 0, 0, 1]
    assert_close identity, Rotations.quat2mat([0.0, 0.0, 0.0, 0.0])
    assert_close identity, Rotations.quat2mat(RbTorchAI.zeros([1, 4]))
  end

  def test_normalize_angles
    assert_close [-Math::PI + 0.5, 1.0], Rotations.normalize_angles([Math::PI + 0.5, 1.0])
    assert_close [-Math::PI + 0.5], Rotations.normalize_angles(Gym::Tensors.tensor([Math::PI + 0.5]))
  end

  def test_rejects_wrong_sizes
    assert_raises(ArgumentError) { Rotations.euler2quat([1.0, 2.0]) }
    assert_raises(ArgumentError) { Rotations.mat2euler(RbTorchAI.zeros([2, 3])) }
  end

  private

  def tensor(values, shape) = Gym::Tensors.tensor(values).reshape(shape)

  # Sprawdza wsad tensorów i pierwszy obrót podany jako tablica.
  def check(name, inputs, size)
    result = Rotations.public_send(name, tensor(inputs, [-1, size]))
    assert_close EXPECTED[name], result, name
    single = Rotations.public_send(name, inputs.first(size))
    assert_instance_of Array, single
    assert_close EXPECTED[name].first(single.flatten.size), single, name
  end
end
