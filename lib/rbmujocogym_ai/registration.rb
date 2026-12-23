# frozen_string_literal: true

module RbMuJoCoGymAI
  # Rejestruje środowiska pod identyfikatorami z Gymnasium-Robotics.
  #
  # @private
  module Registration
    REWARDS = { '' => 'sparse', 'Dense' => 'dense' }.freeze
    FETCH = { 'FetchReach' => Envs::FetchReachEnv, 'FetchPush' => Envs::FetchPushEnv,
              'FetchSlide' => Envs::FetchSlideEnv, 'FetchPickAndPlace' => Envs::FetchPickAndPlaceEnv }.freeze
    # Nazwa zadania i to, co jest w nim celem.
    MANIPULATION = {
      'BlockRotateZ' => [Envs::HandBlockEnv, 'ignore', 'z'],
      'BlockRotateParallel' => [Envs::HandBlockEnv, 'ignore', 'parallel'],
      'BlockRotateXYZ' => [Envs::HandBlockEnv, 'ignore', 'xyz'],
      'BlockFull' => [Envs::HandBlockEnv, 'random', 'xyz'], 'Block' => [Envs::HandBlockEnv, 'random', 'xyz'],
      'EggRotate' => [Envs::HandEggEnv, 'ignore', 'xyz'], 'EggFull' => [Envs::HandEggEnv, 'random', 'xyz'],
      'Egg' => [Envs::HandEggEnv, 'random', 'xyz'], 'PenRotate' => [Envs::HandPenEnv, 'ignore', 'xyz'],
      'PenFull' => [Envs::HandPenEnv, 'random', 'xyz'], 'Pen' => [Envs::HandPenEnv, 'random', 'xyz']
    }.freeze
    TOUCH = { '' => nil, '_BooleanTouchSensors' => 'boolean', '_ContinuousTouchSensors' => 'sensordata' }.freeze
    # Mapa oraz limity kroków dla kulki i mrówki.
    MAZES = {
      'UMaze' => [Envs::Maps::U_MAZE, 300, 700], 'Open' => [Envs::Maps::OPEN, 300, 700],
      'Open_Diverse_G' => [Envs::Maps::OPEN_DIVERSE_G, 300, 700],
      'Open_Diverse_GR' => [Envs::Maps::OPEN_DIVERSE_GR, 300, 700],
      'Medium' => [Envs::Maps::MEDIUM_MAZE, 600, 1000],
      'Medium_Diverse_G' => [Envs::Maps::MEDIUM_MAZE_DIVERSE_G, 600, 1000],
      'Medium_Diverse_GR' => [Envs::Maps::MEDIUM_MAZE_DIVERSE_GR, 600, 1000],
      'Large' => [Envs::Maps::LARGE_MAZE, 800, 1000],
      'Large_Diverse_G' => [Envs::Maps::LARGE_MAZE_DIVERSE_G, 800, 1000],
      'Large_Diverse_GR' => [Envs::Maps::LARGE_MAZE_DIVERSE_GR, 800, 1000]
    }.freeze
    ADROIT = { 'Door' => Envs::AdroitDoorEnv, 'Hammer' => Envs::AdroitHammerEnv, 'Pen' => Envs::AdroitPenEnv,
               'Relocate' => Envs::AdroitRelocateEnv }.freeze

    # Środowiska Gymnasium, na których opiera się MaMuJoCo, i ich limity kroków.
    LOCOMOTION = {
      'Ant' => [Envs::AntEnv, 1000], 'CoupledHalfCheetah' => [Envs::CoupledHalfCheetahEnv, 1000],
      'HalfCheetah' => [Envs::HalfCheetahEnv, 1000],
      'Hopper' => [Envs::HopperEnv, 1000], 'Humanoid' => [Envs::HumanoidEnv, 1000],
      'HumanoidStandup' => [Envs::HumanoidStandupEnv, 1000], 'InvertedPendulum' => [Envs::InvertedPendulumEnv, 1000],
      'InvertedDoublePendulum' => [Envs::InvertedDoublePendulumEnv, 1000], 'Pusher' => [Envs::PusherEnv, 100],
      'Reacher' => [Envs::ReacherEnv, 50], 'Swimmer' => [Envs::SwimmerEnv, 1000],
      'Walker2d' => [Envs::Walker2dEnv, 1000]
    }.freeze

    module_function

    def register_all
      REWARDS.each do |suffix, reward|
        FETCH.each do |name, env|
          Registry.register("#{name}#{suffix}-v4", env, max_episode_steps: 50, reward_type: reward)
        end
        register_hand(suffix, reward)
        register_mazes(suffix, reward)
      end
      ADROIT.each do |name, env|
        { '' => 'dense', 'Sparse' => 'sparse' }.each do |suffix, reward|
          Registry.register("AdroitHand#{name}#{suffix}-v2", env, max_episode_steps: 200, reward_type: reward)
        end
      end
      LOCOMOTION.each { |name, (env, steps)| Registry.register("#{name}-v5", env, max_episode_steps: steps) }
      Registry.register('FrankaKitchen-v1', Envs::KitchenEnv, max_episode_steps: 280)
    end

    def register_hand(suffix, reward)
      Registry.register("HandReach#{suffix}-v3", Envs::HandReachEnv, max_episode_steps: 50, reward_type: reward)
      MANIPULATION.to_a.product(TOUCH.to_a).each do |(name, (env, position, rotation)), (touch, mode)|
        # Oryginał nie ma wersji Full z czujnikami dotyku.
        next if mode && name.end_with?('Full')

        Registry.register("HandManipulate#{name}#{touch}#{suffix}-v1", env,
                          max_episode_steps: 100, reward_type: reward, target_position: position,
                          target_rotation: rotation, **(mode ? { touch_get_obs: mode } : {}))
      end
    end

    def register_mazes(suffix, reward)
      MAZES.each do |name, (map, point_steps, ant_steps)|
        Registry.register("PointMaze_#{name}#{suffix}-v3", Envs::PointMazeEnv, max_episode_steps: point_steps,
                                                                               maze_map: map, reward_type: reward)
        Registry.register("AntMaze_#{name}#{suffix}-v5", Envs::AntMazeEnv, max_episode_steps: ant_steps,
                                                                           maze_map: map, reward_type: reward)
      end
    end
  end

  Registration.register_all
end
