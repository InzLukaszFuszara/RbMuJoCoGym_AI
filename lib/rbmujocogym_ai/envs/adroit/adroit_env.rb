# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dłoń Adroit na ruchomym ramieniu. Akcje od -1 do 1 to położenia stawów w ich zakresach.
    #
    # Podklasa podaje nazwy elementów modelu, obserwację, nagrodę gęstą i warunek sukcesu.
    class AdroitEnv < MujocoEnv
      REWARD_TYPES = %w[dense sparse].freeze
      # Wzmocnienie siłowników nadgarstka i palców.
      GAINS = { 'A_WRJ1'..'A_WRJ0' => 10.0, 'A_FFJ3'..'A_THJ0' => 1.0 }.freeze
      GRASP = 'S_grasp'

      attr_reader :reward_type

      def initialize(file, observation_size:, reward_type: 'dense')
        @reward_type = reward_type.to_s.downcase
        unless REWARD_TYPES.include?(@reward_type)
          raise ArgumentError, "Unknown reward type, expected dense or sparse but got #{reward_type}"
        end

        super(RbMuJoCoGymAI.asset('adroit_hand', file), frame_skip: 5, observation_size: observation_size)
        ranges = model.actuator_ctrlrange.to_a.each_slice(2)
        @control_ranges = ranges.map { |low, high| [(low + high) / 2.0, 0.5 * (high - low)] }
        @action_space = Spaces::Box.new(-1.0, 1.0, shape: [model.nu], dtype: :float32)
        set_gains
      end

      # options: { initial_state: stan z env_state } odtwarza zapisany stan zamiast losowego. Klucz z oryginału,
      # initial_state_dict, działa tak samo.
      def reset(seed: nil, options: nil)
        result, info = super
        options ||= {}
        state = options[:initial_state] || options[:initial_state_dict]
        return [result, info] unless state

        self.env_state = state
        [observation, info]
      end

      def advance(action)
        action = Vec.clip(action_values(action), -1.0, 1.0)
        simulate(action.zip(@control_ranges).map { |value, (center, width)| center + (value * width) })
        success = success?
        reward = reward_type == 'dense' ? dense_reward : sparse_reward(success)
        [reward, false, false, { success: success }]
      end

      # Pełny stan zadania: Hash tablic, który przyjmują env_state= i reset(options: ...).
      def env_state = { qpos: simulation.qpos.to_a, qvel: simulation.qvel.to_a, **task_state }

      def env_state=(state)
        required = { qpos: model.nq, qvel: model.nv, **task_state_sizes }
        values = required.to_h do |key, size|
          value = Tensors.floats(state.fetch(key) { raise ArgumentError, "The state has no #{key}" })
          raise ArgumentError, "#{key} needs #{size} values, got #{value.size}" unless value.size == size

          [key, value]
        end
        restore_task(values)
        set_state(values[:qpos], values[:qvel])
      end

      private

      def sparse_reward(success) = success ? 10.0 : -0.1

      def set_gains
        GAINS.each do |names, gain|
          (simulation.id(:actuator, names.begin)..simulation.id(:actuator, names.end)).each do |index|
            [[model.actuator_gainprm, [gain, 0.0, 0.0]], [model.actuator_biasprm, [0.0, -gain, 0.0]]]
              .each { |view, values| view.row(index).replace(values) }
          end
        end
      end

      def site(name) = simulation.site_position(name)
      def palm = site(GRASP)

      # Wiersz modelu do zapisu, np. model_row(:body_pos, :body, 'frame').
      def model_row(field, type, name) = model.public_send(field).row(simulation.id(type, name))
    end
  end
end
