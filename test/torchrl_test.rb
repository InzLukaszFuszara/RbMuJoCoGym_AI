# frozen_string_literal: true

require 'test_helper'
require 'rbmujocogym_ai/datasets'
require 'rbmujocogym_ai/torchrl'

class TorchRLTest < GymTest
  TorchRL = RbMuJoCoGymAI::TorchRL

  %w[FetchPush-v4 AntMaze_UMaze-v5 AdroitHandDoor-v2 FrankaKitchen-v1].each do |id|
    define_method(:"test_specs_#{id}") do
      env = TorchRL.wrap(Gym.make(id), seed: 0)
      RbTorchRLAI::Envs.check_env_specs(env)
      data = env.rollout(3)
      assert_equal [3], data.batch_size
      assert_equal :float32, data[:observation].dtype
    ensure
      env&.close
    end
  end

  def test_pixels
    source = Gym.make('HalfCheetah-v5', render_mode: 'rgbd_tuple', width: 24, height: 16)
    env = TorchRL.wrap(source, seed: 0, from_pixels: true)
    episode = env.rollout(3)

    assert_equal [3, 4, 16, 24], episode[:next, :pixels].sizes
    assert_equal [3, 17], episode[:observation].sizes
  rescue Gym::RenderingError => e
    skip e.message
  ensure
    env&.close
  end

  def test_vector_env
    source = Gym.make_vec('PointMaze_UMaze-v3', 3, max_episode_steps: 4, autoreset: :disabled)
    env = TorchRL.wrap_vector(source, seed: 0)
    RbTorchRLAI::Envs.check_env_specs(env)
    env.seed = 0
    data = env.rollout(6, break_when_any_done: false)

    assert_equal [3, 6], data.batch_size
    assert_equal [3, 6, 2], data[:next, :desired_goal].sizes
    assert_equal [false, false, false, true, false, false], list(data[:next, :truncated][1].flatten)
    # Po resecie piąty krok zaczyna się od nowej pozycji, a nie od końca poprzedniego epizodu.
    refute_equal list(data[:next, :observation][1][3]), list(data[:observation][1][4])
    assert_equal list(data[:next, :observation][1][4]), list(data[:observation][1][5])
  ensure
    env&.close
  end

  def test_new_seed_leaves_running_episodes
    source = Gym.make_vec('InvertedPendulum-v5', 2, autoreset: :disabled)
    env = TorchRL.wrap_vector(source, seed: 0)
    running = env.reset
    env.seed = 5
    result = env.reset(running.set(:_reset, RbTorchAI.tensor([[true], [false]])))
    current, = source.reset(mask: [false, false])
    assert_close current, result[:observation], tolerance: 1e-6

    # Drugie środowisko dostaje swoje ziarno dopiero teraz.
    result = env.reset(result.set(:_reset, RbTorchAI.tensor([[false], [true]])))
    env.seed = 5
    assert_close env.reset[:observation], result[:observation]
  ensure
    env&.close
  end

  # Stanu MuJoCo nie ma w state_dict, więc wznowione zbieranie zaczyna nowe epizody.
  def test_resumed_collector_starts_new_episodes
    each_kind do |create|
      first, second, third = Array.new(3) { collector(create.call) }
      first.collect
      state = first.state_dict
      refute state.key?(:current)
      results = [second, third].map do |resumed|
        resumed.load_state_dict(state)
        RbTorchAI.manual_seed(0)
        resumed.collect
      end
      key = results.first.leaf_keys.first
      assert_close(*results.map { |data| data.get(key) })
    ensure
      [first, second, third].compact.each { |item| item.env.close }
    end
  end

  def test_batch_size_is_fixed
    each_kind do |create|
      env = create.call
      assert_raises(NotImplementedError) { env.with_batch_size([7]) }
    ensure
      env&.close
    end
  end

  # Urządzenie meta działa bez karty graficznej i pokazuje tensory pozostawione na procesorze.
  def test_results_are_on_the_device_of_the_environment
    each_kind do |create|
      env = create.call
      input = env.rand_action(env.reset)
      env.to('meta')
      [env.step_env(input), env.reset_env(nil)].each do |result|
        result.each_leaf { |key, value| assert_equal 'meta', value.device.to_s, "#{env.class} #{key}" }
      end
    ensure
      env&.close
    end
  end

  def test_pictures_for_the_video_recorder
    each_kind(render_mode: 'rgb_array', width: 24, height: 16) do |create|
      recorder = RbTorchRLAI::Record::VideoRecorder.new(nil)
      env = RbTorchRLAI::Envs::TransformedEnv.new(create.call, RbTorchRLAI::Envs::PixelRenderTransform.new, recorder)
      RbTorchRLAI::Envs.check_env_specs(env, steps: 2)
      assert_equal [3, 16, 24, 3], recorder.frames.sizes
      assert_equal [*env.batch_size, 2, 16, 24, 3], env.rollout(2)[:next, :pixels].sizes
    ensure
      env&.close
    end
  rescue Gym::RenderingError => e
    skip e.message
  end

  def test_pictures_need_render_mode
    each_kind do |create|
      env = create.call
      error = assert_raises(ArgumentError) { env.render(nil) }
      assert_match(/render_mode/, error.message)
    ensure
      env&.close
    end
  end

  def test_transitions
    env = Gym::Datasets::Recorder.new(Gym.make('FetchReach-v4', max_episode_steps: 3))
    2.times { |seed| env.reset(seed: seed) && 3.times { env.step([1.0, 0.0, 0.0, 0.0]) } }
    env.reset
    data = TorchRL.transitions(env.episodes)

    assert_equal [[6], [6, 4], [6, 10]], [data.batch_size, data[:action].sizes, data[:next, :observation].sizes]
    assert_equal [false, false, true] * 2, list(data[:next, :done].flatten)
    assert_equal list(data[:next, :observation][3]), list(data[:observation][4])
    refute_equal list(data[:next, :observation][2]), list(data[:observation][3])
  ensure
    env&.close
  end

  def test_vector_env_needs_disabled_autoreset
    source = Gym.make_vec('InvertedPendulum-v5', 2)
    assert_raises(ArgumentError) { TorchRL.wrap_vector(source) }
  ensure
    source&.close
  end

  def test_kitchen_goals_have_symbol_keys
    env = TorchRL.wrap(Gym.make('FrankaKitchen-v1'), seed: 0)
    assert_equal [2], env.reset[:achieved_goal, :light_switch].sizes
  ensure
    env&.close
  end

  def test_agents_with_equal_spaces_form_one_group
    env = TorchRL.wrap_multi_agent(Gym.make_multi_agent('Ant', '4x2'), seed: 0)
    RbTorchRLAI::Envs.check_env_specs(env)
    data = env.rollout(3)
    assert_equal [3, 4, 2], data[:agents, :action].sizes
    assert_equal [3, 105], data[:state].sizes
    assert_equal [3, 1], data[:next, :reward].sizes
  ensure
    env&.close
  end

  def test_agents_with_different_spaces_are_separate
    env = TorchRL.wrap_multi_agent(Gym.make_multi_agent('Humanoid', '9|8'), seed: 0)
    RbTorchRLAI::Envs.check_env_specs(env)
    assert_equal %i[agent_0 agent_1], env.groups.keys
    assert_equal([[2, 9], [2, 8]], env.groups.keys.map { |agent| env.rollout(2)[agent, :action].sizes })
  ensure
    env&.close
  end

  def test_agents_repeat_the_episode_of_the_source
    source = Gym.make_multi_agent('HalfCheetah', '2x3')
    env = TorchRL.wrap_multi_agent(source, seed: 3, dtype: :float64)
    data = env.rollout(2)
    source.reset(seed: 3)
    actions = data[:agents, :action][0]
    observations, rewards, = source.step({ agent_0: actions[0], agent_1: actions[1] })
    assert_close observations.values.flat_map { |values| floats(values) }, data[:next, :agents, :observation][0]
    assert_close rewards[:agent_0], data[:next, :reward][0]
  ensure
    env&.close
  end

  def test_hindsight
    source = Gym.make('FetchReach-v4')
    episode = TorchRL.wrap(source, seed: 0).rollout(10)
    result = TorchRL::Hindsight.new(source, goals_per_step: 2, seed: 0).call(episode)
    assert_equal [30], result.batch_size
    assert_close episode[:next, :reward], result[:next, :reward].narrow(0, 0, 10)
    check_relabeled(source, result)
    # Ostatni krok epizodu może mieć za cel tylko własny wynik.
    assert_equal 0.0, result[:next, :reward][19].item
  ensure
    source&.close
  end

  def test_hindsight_terminates_reached_goals
    source = Gym.make('PointMaze_UMaze-v3', continuing_task: false)
    episode = TorchRL.wrap(source, seed: 0).rollout(5)
    result = TorchRL::Hindsight.new(source, goals_per_step: 1, seed: 0).call(episode)
    assert result[:next, :terminated][9].item
    assert result[:next, :done][9].item
  ensure
    source&.close
  end

  def test_hindsight_needs_goals
    with_env('AdroitHandPen-v2') { |env| assert_raises(ArgumentError) { TorchRL::Hindsight.new(env) } }
  end

  private

  # Podaje funkcje, które tworzą środowisko każdego rodzaju: jedno, wsad i wielu agentów.
  def each_kind(**options)
    yield -> { TorchRL.wrap(Gym.make('HalfCheetah-v5', **options), seed: 0) }
    yield -> { TorchRL.wrap_vector(Gym.make_vec('HalfCheetah-v5', 2, autoreset: :disabled, **options), seed: 0) }
    yield -> { TorchRL.wrap_multi_agent(Gym.make_multi_agent('HalfCheetah', '2x3', **options), seed: 0) }
  end

  def collector(env) = RbTorchRLAI::Collectors::Collector.new(env, frames_per_batch: 4)

  def check_relabeled(source, result)
    rewards = source.compute_reward(result[:next, :achieved_goal], result[:next, :desired_goal])
    assert_close rewards, result[:next, :reward]
    assert_close result[:desired_goal], result[:next, :desired_goal]
  end
end
