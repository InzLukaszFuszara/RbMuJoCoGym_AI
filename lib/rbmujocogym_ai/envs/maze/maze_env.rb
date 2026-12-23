# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Robot ma dojść do celu w labiryncie. Podklasa wybiera robota.
    class MazeEnv < GoalEnv
      include Rendering::Renderable

      # Odległość od celu w metrach, przy której jest on osiągnięty.
      GOAL_RADIUS = 0.45
      REWARD_TYPES = %w[sparse dense].freeze

      attr_reader :maze, :goal, :agent, :reward_type

      # continuing_task: epizod trwa po osiągnięciu celu. reset_target: losuje wtedy nowy cel.
      # position_noise_range: losowe przesunięcie startu i celu jako część boku pola.
      # Blok tworzy środowisko robota z podanego pliku modelu.
      def initialize(agent_path:, maze_map:, scale:, height:, reward_type: 'sparse', continuing_task: true,
                     reset_target: false, position_noise_range: 0.25, &agent)
        super()
        @reward_type = reward_type.to_s
        raise ArgumentError, "Unknown reward type #{reward_type}" unless REWARD_TYPES.include?(@reward_type)

        @continuing_task = continuing_task
        @reset_target = reset_target
        @noise = position_noise_range * scale
        @maze = Maze.new(maze_map, scale: scale, height: height)
        @agent = maze.with_model(agent_path, &agent)
        @action_space = @agent.action_space
        @observation_space = goal_space(@agent.observation_space.shape.first - hidden_values, 2)
      end

      # options: { goal_cell: [wiersz, kolumna], reset_cell: [wiersz, kolumna] }, oba klucze są opcjonalne.
      def reset(seed: nil, options: nil)
        super
        options ||= {}
        @goal = add_noise(options[:goal_cell] ? maze.free_cell_to_xy(options[:goal_cell]) : random_goal)
        start = options[:reset_cell] ? maze.free_cell_to_xy(options[:reset_cell]) : random_start
        agent.init_qpos[0, 2] = add_noise(start)
        move_target
        _values, info = agent.reset(seed: seed)
        [observation, info.merge(success: reached?)]
      end

      def step(action)
        _values, _reward, _terminated, _truncated, info = agent.step(action)
        info = info.merge(success: reached?)
        result = [observation, compute_reward(position, goal, info), compute_terminated(position, goal, info),
                  compute_truncated(position, goal, info), info]
        change_goal if info[:success] && @continuing_task && @reset_target
        result
      end

      def observation = goal_observation(agent.observation_values.drop(hidden_values), position, goal)

      # Nagroda rzadka: 1 w celu i 0 poza nim. Gęsta: exp(-odległość).
      def compute_reward(achieved_goal, desired_goal, _info = {})
        distance = Tensors.distance(achieved_goal, desired_goal)
        return Tensors.number(distance <= GOAL_RADIUS) if reward_type == 'sparse'

        distance.is_a?(Float) ? Math.exp(-distance) : (-distance).exp
      end

      # Dla wsadu zwraca tensor bool, a w zadaniu ciągłym zawsze false.
      def compute_terminated(achieved_goal, desired_goal, _info = {})
        !@continuing_task && Tensors.distance(achieved_goal, desired_goal) <= GOAL_RADIUS
      end

      def dt = agent.dt
      def simulation = agent.simulation

      def close
        super
        agent.close
      end

      private

      # Liczba początkowych wartości obserwacji robota, które są tylko w :achieved_goal.
      def hidden_values = 0

      def position = simulation.qpos.first(2)
      def reached? = Vec.distance(position, goal) <= GOAL_RADIUS
      def add_noise(point) = point.map { |value| value + np_random.uniform(-@noise, @noise) }
      def random_goal = maze.goal_locations[np_random.integers(maze.goal_locations.size)]

      # Losowe pole startu dalej niż pół boku pola od celu.
      def random_start
        locations = maze.reset_locations
        far = ->(point) { Vec.distance(point, goal) > 0.5 * maze.scale }
        raise Error, 'The maze has no start cell away from the goal' if locations.none?(&far)

        loop do
          point = locations[np_random.integers(locations.size)]
          return point if far.call(point)
        end
      end

      def change_goal
        return if maze.goal_locations.size < 2

        @goal = add_noise(random_goal) while reached?
        move_target
      end

      def move_target
        simulation.model.site_pos.row(simulation.id(:site, 'target')).replace([*goal, maze.target_height])
      end
    end
  end
end
