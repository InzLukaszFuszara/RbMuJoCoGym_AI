# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Robot Franka w kuchni wykonuje wybrane zadania, np. otwiera mikrofalówkę i przestawia czajnik.
    #
    # Cele są Hash z nazwą zadania i położeniem stawów przedmiotu. Nagrodą jest liczba zadań ukończonych w tym kroku.
    class KitchenEnv < GoalEnv
      include SimulationAccess

      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 2.2, azimuth: 70.0, elevation: -35.0, lookat: [-0.2, 0.5, 2.0] }.freeze

      # Indeksy `qpos` każdego elementu kuchni.
      ELEMENTS = {
        'bottom burner' => [11, 12], 'top burner' => [15, 16], 'light switch' => [17, 18], 'slide cabinet' => [19],
        'hinge cabinet' => [20, 21], 'microwave' => [22], 'kettle' => [23, 24, 25, 26, 27, 28, 29]
      }.freeze

      # Docelowe położenia elementów.
      GOALS = {
        'bottom burner' => [-0.88, -0.01], 'top burner' => [-0.92, -0.01], 'light switch' => [-0.69, -0.05],
        'slide cabinet' => [0.37], 'hinge cabinet' => [0.0, 1.45], 'microwave' => [-0.75],
        'kettle' => [-0.23, 0.75, 1.62, 0.99, 0.0, 0.0, -0.06]
      }.freeze

      # Nazwy wszystkich zadań.
      TASKS = GOALS.keys.freeze

      # Położenia początkowe robota i elementów.
      INITIAL_QPOS = [
        0.148388023, -1.76848573, 1.84390296, -2.4768576, 0.260252026, 0.712533105, 1.59515394, 0.0479267505,
        0.0371350919, -0.00026627985, -5.18043486e-05, 3.1287722e-05, -4.51199853e-05, -3.90842156e-06,
        -4.22629655e-05, 6.28065475e-05, 4.04984708e-05, 0.000462730939, -0.000226906415, -0.000465501369,
        -0.00644129196, -0.00177048263, 0.00108009684, -0.26939744, 0.350383255, 1.61944683, 1.00618764,
        0.0040639512, -0.00662095997, -0.000268278933
      ].freeze
      # Odległość od celu, przy której zadanie jest ukończone.
      THRESHOLD = 0.3

      # observation: ostatnia obserwacja. Szum jest losowany raz na krok, więc nie jest liczona ponownie.
      attr_reader :robot, :goal, :tasks_to_complete, :observation

      # terminate_on_tasks_completed: koniec epizodu po ukończeniu wszystkich zadań.
      # remove_task_when_completed: każde zadanie nagradzane jest tylko raz.
      def initialize(tasks_to_complete: TASKS, terminate_on_tasks_completed: true, remove_task_when_completed: true,
                     object_noise_ratio: 0.0005, robot_noise_ratio: 0.01)
        super()
        unknown = tasks_to_complete - TASKS
        raise ArgumentError, "Unknown tasks: #{unknown.join(', ')}" unless unknown.empty?

        @goal = GOALS.slice(*tasks_to_complete)
        @terminate_on_completion = terminate_on_tasks_completed
        @remove_completed = remove_task_when_completed
        @object_noise_ratio = object_noise_ratio
        start_tasks
        @robot = FrankaEnv.new(robot_noise_ratio: robot_noise_ratio)
        @robot.init_qpos = INITIAL_QPOS
        @action_space = @robot.action_space
        @observation_space = kitchen_space
      end

      # Zaczyna epizod ze wszystkimi zadaniami.
      def reset(seed: nil, options: nil)
        super
        start_tasks
        values, = robot.reset(seed: seed)
        @observation = task_observation(values)
        [observation, task_info([])]
      end

      # Nagroda to liczba zadań ukończonych w tym kroku.
      def step(action)
        values, = robot.step(action)
        @observation = task_observation(values)
        completed = completed_tasks(observation[:achieved_goal], goal)
        @tasks_to_complete -= completed if @remove_completed
        @episode_completions |= completed
        finished = @terminate_on_completion && @episode_completions.size == goal.size
        [observation, completed.size.to_f, finished, false, task_info(completed)]
      end

      # Liczba zadań z tasks_to_complete, które spełniają cel.
      def compute_reward(achieved_goal, desired_goal, _info = {})
        completed_tasks(achieved_goal, desired_goal).size.to_f
      end

      # Czas jednego kroku w sekundach.
      def dt = robot.dt

      # Liczba kroków symulacji na jeden krok środowiska.
      def frame_skip = robot.frame_skip

      # Symulacja robota i kuchni.
      def simulation = robot.simulation

      # Zwalnia obraz i symulację.
      def close
        super
        robot.close
      end

      private

      def start_tasks
        @tasks_to_complete = goal.keys
        @episode_completions = []
      end

      def task_info(completed)
        { tasks_to_complete: tasks_to_complete.dup, step_task_completions: completed,
          episode_task_completions: @episode_completions.dup }
      end

      def completed_tasks(achieved_goal, desired_goal)
        tasks_to_complete.select do |task|
          Vec.distance(Tensors.floats(achieved_goal[task]), Tensors.floats(desired_goal[task])) < THRESHOLD
        end
      end

      # Obserwacja robota, a po niej położenia i prędkości przedmiotów z szumem.
      def task_observation(robot_values)
        joints = FrankaEnv::JOINTS
        positions = simulation.qpos.to_a
        objects = robot.noisy(positions.drop(joints), robot.position_noise.drop(joints - 1), @object_noise_ratio) +
                  robot.noisy(simulation.qvel.to_a.drop(joints), robot.velocity_noise.drop(joints), @object_noise_ratio)
        { observation: Tensors.vector(Tensors.floats(robot_values) + objects),
          achieved_goal: goal.to_h { |task, _| [task, Tensors.vector(positions.values_at(*ELEMENTS[task]))] },
          desired_goal: goal.transform_values { |values| Tensors.vector(values) } }
      end

      def kitchen_space
        box = ->(size) { Spaces::Box.new(-Float::INFINITY, Float::INFINITY, shape: [size]) }
        goals = Spaces::Dict.new(goal.transform_values { |values| box.call(values.size) })
        size = robot.observation_space.shape.first + model.nq + model.nv - (2 * FrankaEnv::JOINTS)
        Spaces::Dict.new(observation: box.call(size), achieved_goal: goals, desired_goal: goals)
      end
    end
  end
end
