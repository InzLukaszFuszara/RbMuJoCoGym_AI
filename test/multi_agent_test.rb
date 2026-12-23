# frozen_string_literal: true

require 'test_helper'

class MultiAgentTest < GymTest
  # Porównanie z MaMuJoCo: to samo ziarno i te same akcje.
  Reference::DATA['multi_agent'].each do |expected|
    scenario, agent_conf, agent_obsk = expected.values_at('scenario', 'agent_conf', 'agent_obsk')
    define_method(:"test_#{scenario}_#{agent_conf}_#{agent_obsk}") do
      with_agents(scenario, agent_conf, agent_obsk: agent_obsk) do |env|
        observations, = env.reset(seed: Reference::DATA['seed'])
        assert_observations expected['reset'], observations
        expected['rewards'].each_with_index do |reward, index|
          actions = env.map_global_action_to_local_actions(Reference.action(index + 1, expected['actions']))
          observations, rewards, = env.step(actions)
          rewards.each_value { |value| assert_in_delta reward, value, 1e-8, "nagroda w kroku #{index + 1}" }
        end
        assert_observations expected['last'], observations
        assert_close expected['state'], env.state, tolerance: 1e-8
      end
    end
  end

  def test_interface
    with_agents('Ant', '4x2') do |env|
      assert_empty env.agents
      _, infos = env.reset(seed: 0)
      agents = %i[agent_0 agent_1 agent_2 agent_3]
      assert_equal [agents, agents, agents], [env.possible_agents, env.agents, infos.keys]
      results = env.step(env.action_spaces.transform_values(&:sample))
      results.each { |result| assert_equal agents, result.keys }
      results.first.each { |agent, values| assert env.observation_space(agent).contains?(values) }
      assert_equal [2], env.action_space(:agent_0).shape
    end
  end

  def test_episode_ends_for_everyone
    with_agents('HalfCheetah', '2x3', max_episode_steps: 1) do |env|
      env.reset(seed: 0)
      _, _, terminated, truncated, = env.step(env.action_spaces.transform_values { [0.0] * 3 })
      assert_equal [[false], [true]], [terminated.values.uniq, truncated.values.uniq]
      assert_empty env.agents
    end
  end

  def test_actions_are_mapped_both_ways
    with_agents('Ant', '2x4d') do |env|
      action = Array.new(8) { |index| index / 10.0 }
      local = env.map_global_action_to_local_actions(action)
      # Nogi po przekątnej: hip1, ankle1, hip4, ankle4.
      assert_close [0.2, 0.3, 0.0, 0.1], local[:agent_0]
      assert_close action, env.map_local_actions_to_global_action(local)
      assert_raises(ArgumentError) { env.step({ agent_0: [0.0] * 4 }) }
      assert_raises(ArgumentError) { env.step({ agent_0: [0.0] * 4, agent_1: [0.0] * 3 }) }
    end
  end

  [%w[Ant 4x2], %w[HalfCheetah 6x1], %w[Hopper 3x1], %w[Walker2d 2x3], %w[CoupledHalfCheetah 1p1],
   ['Humanoid', '9|8'], %w[ManySegmentAnt 2x2]].each do |scenario, agent_conf|
    define_method(:"test_observations_are_parts_of_the_state_#{scenario}") do
      with_agents(scenario, agent_conf) do |env|
        observations, = env.reset(seed: 1)
        env.map_global_state_to_local_observations(env.state).each do |agent, values|
          assert_close observations[agent], values, agent, tolerance: 0
        end
      end
    end
  end

  def test_state_is_rebuilt_from_observations
    with_agents('HalfCheetah', '2x3') do |env|
      observations, = env.reset(seed: 1)
      assert_close env.state, env.map_local_observations_to_global_state(observations), tolerance: 0
    end
    with_agents('HalfCheetah', '2x3', agent_obsk: 0, global_categories: %i[qvel]) do |env|
      observations, = env.reset(seed: 1)
      assert_raises(Gym::Error) { env.map_local_observations_to_global_state(observations) }
    end
    with_agents('Reacher', '2x1') { |env| assert_raises(Gym::Error) { env.map_global_state_to_local_observations([0.0] * 10) } }
  end

  def test_single_agent
    with_agents('Hopper') do |env|
      observations, = env.reset(seed: 0)
      assert_equal %i[agent_0], observations.keys
      assert_close env.state, observations[:agent_0]
      assert_close env.state, env.map_local_observations_to_global_state(observations)
    end
  end

  def test_own_factorization
    joints = %w[thigh leg foot].each_with_index.map { |name, index| Envs::Node.joint(name, index - 3, index) }
    parts = Envs::Factorization.new(agents: [joints.first(2), joints.last(1)], edges: [joints.last(2)], globals: [])
    with_agents('Hopper', factorization: parts, local_categories: [%i[qpos qvel], %i[qvel]]) do |env|
      assert_equal [5, 3], env.reset(seed: 0).first.values.map(&:numel)
    end
    broken = Envs::Factorization.new(agents: [joints.first(2)], edges: [], globals: [])
    assert_raises(ArgumentError) { with_agents('Hopper', factorization: broken) }
  end

  def test_own_environment
    env = Envs::HopperEnv.new(ctrl_cost_weight: 0.0)
    with_agents('Hopper', '3x1', env: env) do |agents|
      agents.reset(seed: 0)
      _, _, _, _, infos = agents.step(agents.action_spaces.transform_values { [1.0] })
      assert_equal 0.0, infos[:agent_0][:reward_ctrl]
    end
  end

  def test_unknown_names
    assert_raises(ArgumentError) { Gym.make_multi_agent('Ant', '3x3') }
    assert_raises(ArgumentError) { Gym.make_multi_agent('ManySegmentAnt') }
    assert_raises(ArgumentError) { Gym.make_multi_agent('ManySegmentSwimmer', '1x1') }
    assert_raises(ArgumentError) { Gym.make_multi_agent('InvertedPendulum', '1x1') }
    assert_raises(Gym::UnknownEnvironmentError) { Gym.make_multi_agent('Missing', '1x1') }
  end

  private

  def with_agents(scenario, agent_conf = nil, **options)
    env = Gym.make_multi_agent(scenario, agent_conf, **options)
    yield env if block_given?
  ensure
    env&.close
  end

  def assert_observations(expected, actual)
    assert_equal expected.keys, actual.keys.map(&:to_s)
    expected.each { |agent, values| assert_close values, actual[agent.to_sym], agent, tolerance: 1e-8 }
  end
end
