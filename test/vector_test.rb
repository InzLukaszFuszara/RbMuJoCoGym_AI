# frozen_string_literal: true

require 'test_helper'
require 'open3'
require 'rbconfig'

class VectorEnvTest < GymTest
  # Własne środowisko bez symulacji i ze stanem w tensorach.
  class Counter
    Gym = RbMuJoCoGymAI

    attr_reader :closed

    def reset(**)
      @count = 0
      [observation, {}]
    end

    def step(_action) = [observation(@count += 1), 1.0, @count == 2, false, {}]
    def observation(value = @count) = RbTorchAI.tensor([value.to_f], dtype: :float64)
    def observation_space = Gym::Spaces::Box.new([0], [9])
    def action_space = Gym::Spaces::Box.new([-1], [1])
    def unwrapped = self
    def close = @closed = true
  end

  def with_vec(id, count, **options)
    env = Gym.make_vec(id, count, **options)
    yield env
  ensure
    env&.close
  end

  def flat(value) = value.is_a?(Hash) ? value.sort.flat_map { |_, item| flat(item) } : floats(value)

  # Wsad z wątkami i bez nich ma dać co do bitu to samo, co osobne środowiska.
  %w[FetchPickAndPlace-v4 HandManipulateBlock-v1 AntMaze_UMaze-v5 PointMaze_UMaze-v3 AdroitHandDoor-v2
     FrankaKitchen-v1 Humanoid-v5].each do |id|
    [1, 3, nil].each do |threads|
      define_method(:"test_#{id}_with_#{threads || 'automatic'}_threads_equals_separate_envs") do
        with_vec(id, 3, threads: threads) { |env| assert_same_as_separate(id, env) }
      end
    end
  end

  def assert_same_as_separate(id, env, steps: 14)
    separate = Array.new(env.num_envs) { Gym.make(id) }
    observations, = env.reset(seed: 7)
    expected = separate.each_with_index.map { |item, index| item.reset(seed: 7 + index).first }
    assert_equal expected.map { |item| flat(item) }, rows(observations)
    steps.times { |step| compare_step(env, separate, actions(env, step)) }
  ensure
    separate&.each(&:close)
  end

  def actions(env, step)
    size = env.single_action_space.low.size
    Array.new(env.num_envs) { |index| Reference.action(step + (5 * index), size) }
  end

  def compare_step(env, separate, actions)
    observations, rewards, terminated, truncated, infos = env.step(actions)
    expected = separate.zip(actions).map { |item, action| item.step(action) }
    assert_equal expected.map { |item| flat(item[0]) }, rows(observations)
    assert_equal expected.map { |item| item[1].to_f }, list(rewards)
    assert_equal expected.map { |item| [item[2], item[3]] }, list(terminated).zip(list(truncated))
    assert_equal expected.map { |item| item[4].keys }, infos.map(&:keys)
  end

  # Obserwacje kolejnych środowisk ze wsadu.
  def rows(value)
    return list(value) unless value.is_a?(Hash)

    value.sort.map { |_, item| rows(item) }.transpose.map(&:flatten)
  end

  def test_shapes
    with_vec('FetchReach-v4', 2) do |env|
      observations, infos = env.reset(seed: [3, 4])
      assert_equal [2, 10], observations[:observation].sizes
      assert_equal 2, infos.size
      observations, rewards, terminated, = env.step(env.sample_actions)
      assert_equal [2, 3], observations[:desired_goal].sizes
      assert_equal [:float64, [2]], [rewards.dtype, rewards.sizes]
      assert_equal [:bool, [2]], [terminated.dtype, terminated.sizes]
    end
  end

  def test_next_step_autoreset
    with_vec('PointMaze_UMaze-v3', 2, max_episode_steps: 2) do |env|
      env.reset(seed: 0)
      zeros = [[0.0, 0.0]] * 2
      env.step(zeros)
      last, _, _, truncated, = env.step(zeros)
      assert_equal [true, true], list(truncated)
      first, rewards, _, truncated, = env.step(zeros)
      assert_equal [[0.0, 0.0], [false, false]], [list(rewards), list(truncated)]
      refute_equal list(last[:observation]), list(first[:observation])
    end
  end

  def test_same_step_autoreset
    with_vec('PointMaze_UMaze-v3', 2, max_episode_steps: 2, autoreset: :same_step) do |env|
      env.reset(seed: 0)
      env.step([[0.0, 0.0]] * 2)
      first, _, _, truncated, infos = env.step([[0.0, 0.0]] * 2)
      assert_equal [true, true], list(truncated)
      final = infos.first[:final_observation]
      assert_instance_of RbTorchAI::Tensor, final[:observation]
      refute_equal list(final[:observation]), list(first[:observation][0])
      assert infos.first[:final_info].key?(:success)
      assert_equal [false, false], list(env.step([[0.0, 0.0]] * 2)[3])
    end
  end

  def test_disabled_autoreset_and_mask
    with_vec('PointMaze_UMaze-v3', 2, max_episode_steps: 1, autoreset: :disabled) do |env|
      assert_raises(Gym::ResetNeededError) { env.reset(mask: [true, false]) }
      env.reset(seed: 0)
      last, = env.step([[1.0, 1.0]] * 2)
      assert_raises(Gym::ResetNeededError) { env.step([[1.0, 1.0]] * 2) }
      after, = env.reset(mask: RbTorchAI.tensor([[false], [true]], dtype: :bool))
      assert_equal list(last[:observation][0]), list(after[:observation][0])
      refute_equal list(last[:observation][1]), list(after[:observation][1])
    end
  end

  def test_envs_without_a_simulation
    %i[next_step same_step].each do |autoreset|
      env = Gym::VectorEnv.new(2, autoreset: autoreset) { Counter.new }
      env.reset
      seen = Array.new(4) { list(env.step([[0.0], [0.0]]).first.flatten).first }
      assert_equal autoreset == :next_step ? [1.0, 2.0, 0.0, 1.0] : [1.0, 0.0, 1.0, 0.0], seen
      env.close
      assert env.envs.all?(&:closed)
    end
  end

  # Nakładka użytkownika dostaje tensory, tak jak w pojedynczym środowisku.
  class Doubled < Gym::Wrappers::Wrapper
    def step(action)
      observation, *rest = env.step(action)
      [observation * 2, *rest]
    end
  end

  def test_custom_wrapper_gets_tensors
    plain = Gym.make_vec('InvertedPendulum-v5', 2)
    doubled = Gym::VectorEnv.new(2) { Doubled.new(Gym.make('InvertedPendulum-v5')) }
    results = [plain, doubled].map do |env|
      env.reset(seed: 1)
      floats(env.step([[0.1], [0.2]]).first)
    end
    assert_close results[0].map { |value| value * 2 }, results[1]
  ensure
    [plain, doubled].compact.each(&:close)
  end

  # Środowisko z wsadu można dalej używać osobno.
  def test_member_env_works_alone
    with_vec('HalfCheetah-v5', 2) do |env|
      env.reset(seed: 0)
      env.step(env.sample_actions)
      assert_instance_of RbTorchAI::Tensor, env.envs.first.step([0.0] * 6).first
    end
  end

  def test_errors
    assert_raises(ArgumentError) { Gym.make_vec('HalfCheetah-v5', 0) }
    assert_raises(ArgumentError) { Gym.make_vec('HalfCheetah-v5', 1, autoreset: :never) }
    assert_raises(ArgumentError) { Gym::VectorEnv.new(2) { |i| Gym.make(%w[HalfCheetah-v5 Humanoid-v5][i]) } }
    with_vec('HalfCheetah-v5', 2) do |env|
      assert_raises(Gym::ResetNeededError) { env.step([[0.0] * 6] * 2) }
      assert_raises(ArgumentError) { env.reset(seed: [1]) }
      env.reset
      assert_raises(ArgumentError) { env.step([0.0] * 6) }
    end
  end

  # Program bez close w osobnym procesie. Każde usunięcie zestawu, czyli koniec jego wątków, wypisuje wiersz "deleted".
  def run_unclosed(code)
    setup = <<~RUBY
      require 'rbmujocogym_ai'
      MuJoCo.singleton_class.prepend(Module.new do
        def mjb_delete_batch(batch) = super.tap { $stdout.syswrite("deleted\n") }
      end)
      # Wątki powstają przy pierwszym kroku.
      def start
        RbMuJoCoGymAI.make_vec('PointMaze_UMaze-v3', 2, threads: 2).tap do |envs|
          envs.reset(seed: 0)
          envs.step([[0.0, 0.0]] * 2)
        end
      end
    RUBY
    library = File.expand_path('../lib', __dir__)
    output, status = Open3.capture2e(RbConfig.ruby, '-W0', '-I', library, '-e', setup + code)
    assert_predicate status, :success?, output
    output.split
  end

  # Wątki muszą skończyć się, zanim Ruby usunie z pamięci bibliotekę MuJoCo. Inaczej program czasem kończy się awarią.
  def test_threads_end_with_the_program
    assert_equal %w[end deleted], run_unclosed("$envs = start\n$stdout.syswrite(\"end\\n\")")
  end

  def test_threads_end_after_exit
    assert_equal %w[deleted], run_unclosed("$envs = start\nexit")
  end

  def test_closed_threads_do_not_end_again
    assert_equal %w[deleted end], run_unclosed("$envs = start\n2.times { $envs.close }\n$stdout.syswrite(\"end\\n\")")
  end

  def test_unused_envs_end_their_threads
    code = <<~RUBY
      def leave(count) = count.times { start }
      leave(5)
      GC.start
      $stdout.syswrite("end\n")
    RUBY
    output = run_unclosed(code)

    assert_equal 5, output.count('deleted')
    assert_operator output.index('end'), :>, 0, 'GC should delete unused batches'
  end

  # Proces potomny nie ma wątków rodzica, więc nie może na nie czekać.
  def test_forked_process_leaves_the_threads_of_its_parent
    skip 'fork is not available' unless Process.respond_to?(:fork)
    code = <<~RUBY
      $envs = start
      child = fork { $stdout.syswrite("child\n") }
      50.times { break if Process.wait(child, Process::WNOHANG); sleep 0.2 }
      $stdout.syswrite($?&.success? ? "ended\n" : "hangs\n")
      Process.kill(:KILL, child) unless $?
    RUBY
    assert_equal %w[child ended deleted], run_unclosed(code)
  end
end
