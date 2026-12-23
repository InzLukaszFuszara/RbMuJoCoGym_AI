# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Wspólna część środowisk Fetch i Shadow Hand, dobra też jako początek własnego środowiska z celem.
    #
    # Klasa pochodna definiuje observation_values, achieved_goal oraz prywatne apply_action i sample_goal. Może też
    # zmienić prywatne: setup (przygotowanie modelu), reset_simulation (losowy stan; false każe losować jeszcze raz),
    # after_step i prepare_image (znaczniki na obrazie). Te nazwy są częścią publicznego API, a przykład jest
    # w TUTORIAL.md.
    class RobotEnv < GoalEnv
      include Simulated
      include RewardType

      # Bieżący cel jako tablica liczb.
      attr_reader :goal
      # Odległość od celu, przy której zadanie jest wykonane.
      attr_reader :distance_threshold

      def initialize(model_path:, action_size:, initial_qpos:, reward_type:, distance_threshold:, substeps: 20)
        super()
        self.reward_type = reward_type
        @distance_threshold = distance_threshold
        @frame_skip = substeps
        @simulation = Simulation.new(model_path)
        setup(initial_qpos)
        remember_initial_state
        @action_space = Spaces::Box.new(-1.0, 1.0, shape: [action_size], dtype: :float32)
        @observation_space = goal_space(observation_values.size, achieved_goal.size)
      end

      # Losuje stan i cel. Zwraca `[observation, info]`.
      def reset(seed: nil, options: nil)
        super
        # Losowy stan może być niepoprawny, np. gdy przedmiot spadł z dłoni. Wtedy losowany jest następny.
        nil until reset_simulation
        @goal = sample_goal
        [observation, {}]
      end

      # Wykonuje akcję -1..1. `info[:is_success]` mówi, czy cel jest osiągnięty.
      def step(action)
        apply_action(Vec.clip(action_values(action), -1.0, 1.0))
        simulation.step(@frame_skip)
        after_step
        achieved = achieved_goal
        info = { is_success: success?(achieved, goal) }
        [observation, compute_reward(achieved, goal, info), compute_terminated(achieved, goal, info),
         compute_truncated(achieved, goal, info), info]
      end

      # Bieżąca obserwacja: Hash z tensorami :observation, :achieved_goal i :desired_goal.
      def observation = goal_observation(observation_values, achieved_goal, goal)

      # Nagroda rzadka: 0 w celu i -1 poza nim. Gęsta: odległość od celu ze znakiem minus.
      def compute_reward(achieved_goal, desired_goal, _info = {})
        distance = Tensors.distance(achieved_goal, desired_goal)
        sparse? ? Tensors.number(distance <= distance_threshold) - 1.0 : -distance
      end

      # Czy cel jest osiągnięty: true lub false, a dla wsadu tensor bool.
      def success?(achieved_goal, desired_goal)
        Tensors.distance(achieved_goal, desired_goal) < distance_threshold
      end

      private

      # Jednorazowe przygotowanie symulacji po wczytaniu modelu.
      def setup(initial_qpos)
        initial_qpos.each { |name, value| simulation.set_joint_qpos(name, value) }
        simulation.forward
      end

      def after_step; end

      # Oryginał przelicza stan przed narysowaniem, bo po kroku położenia brył są spóźnione o jeden krok symulacji.
      def prepare_image(data) = MuJoCo.mj_forward(model, data)

      # Pokazuje znacznik w podanym punkcie.
      def show_site(data, name, position) = data.site_xpos.row(simulation.id(:site, name)).replace(position)

      def remember_initial_state
        @initial_time = data.time
        @initial_qpos = simulation.qpos.to_a
        @initial_qvel = simulation.qvel.to_a
      end

      def restore_initial_state
        data.time = @initial_time
        simulation.qpos.replace(@initial_qpos)
        simulation.qvel.replace(@initial_qvel)
      end

      def reset_simulation
        simulation.reset_data
        restore_initial_state
        simulation.forward
        true
      end
    end
  end
end
