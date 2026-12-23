# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Wspólna część Humanoid i HumanoidStandup: obserwacja z siłami i bezwładnością części ciała.
    class HumanoidBaseEnv < LocomotionEnv
      # Pomija świat, a w siłach siłowników także swobodny staw tułowia.
      DETAILS = { cinert: (10..), cvel: (6..), qfrc_actuator: (6..), cfrc_ext: (6..) }.freeze

      # Górna granica kosztu kontaktu.
      COST_LIMIT = 10.0

      # details: które z wielkości DETAILS trafiają do obserwacji.
      def initialize(model_path:, contact_cost_weight:, ctrl_cost_weight: 0.1, reset_noise_scale: 1e-2,
                     exclude_position: true, details: DETAILS.keys)
        @costs = { ctrl: ctrl_cost_weight, contact: contact_cost_weight }
        @exclude_position = exclude_position
        @details = DETAILS.slice(*details)
        super(model_path, frame_skip: 5, reset_noise_scale: reset_noise_scale)
      end

      # Położenia i prędkości oraz wielkości wybrane w `details`.
      def layout = { **super, **@details }

      private

      def hidden_positions = @exclude_position ? 2 : 0

      def tendon_info
        { tendon_length: simulation.values(:ten_length), tendon_velocity: simulation.values(:ten_velocity) }
      end

      def ctrl_cost
        control = simulation.ctrl.to_a
        @costs[:ctrl] * Vec.dot(control, control)
      end

      def contact_cost
        forces = simulation.values(:cfrc_ext)
        [@costs[:contact] * Vec.dot(forces, forces), COST_LIMIT].min
      end
    end

    # Człowiek idzie do przodu i nie może upaść. Odpowiednik Humanoid-v5.
    class HumanoidEnv < HumanoidBaseEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0, lookat: [0.0, 0.0, 2.0], elevation: -20.0 }.freeze

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'humanoid.xml'), forward_reward_weight: 1.25,
                     contact_cost_weight: 5e-7, healthy_reward: 5.0, terminate_when_unhealthy: true,
                     healthy_z_range: (1.0..2.0), **options)
        @weights = { forward: forward_reward_weight, healthy: healthy_reward }
        @terminate_when_unhealthy = terminate_when_unhealthy
        @healthy_z_range = healthy_z_range
        super(model_path: model_path, contact_cost_weight: contact_cost_weight, **options)
      end

      def healthy?
        height = simulation.qpos[2]
        height > @healthy_z_range.begin && height < @healthy_z_range.end
      end

      private

      # Położenie środka masy.
      def position
        masses = @masses ||= model.body_mass.to_a
        points = simulation.values(:xipos).each_slice(3).to_a
        Array.new(2) { |axis| masses.zip(points).sum(0.0) { |mass, point| mass * point[axis] } / masses.sum }
      end

      def terminated? = @terminate_when_unhealthy && !healthy?
      def reset_info = plane_info.merge(tendon_info)

      def rewards(_action, speed)
        { reward_survive: healthy? ? @weights[:healthy] : 0.0, reward_forward: @weights[:forward] * speed,
          reward_ctrl: -ctrl_cost, reward_contact: -contact_cost }
      end
    end

    # Leżący człowiek ma wstać. Odpowiednik HumanoidStandup-v5.
    class HumanoidStandupEnv < HumanoidBaseEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 4.0, lookat: [0.0, 0.0, 0.8925], elevation: -20.0 }.freeze

      def initialize(model_path: RbMuJoCoGymAI.asset('mujoco', 'humanoidstandup.xml'), uph_cost_weight: 1.0,
                     impact_cost_weight: 5e-7, **options)
        @uph_cost_weight = uph_cost_weight
        super(model_path: model_path, contact_cost_weight: impact_cost_weight, **options)
      end

      private

      def position = []

      def reset_info
        plane_info.slice(:x_position, :y_position).merge(height_info(2), tendon_info)
      end

      def rewards(_action, _speed)
        { reward_linup: @uph_cost_weight * simulation.qpos[2] / simulation.timestep, reward_quadctrl: -ctrl_cost,
          reward_impact: -contact_cost, reward_constant: 1.0 }
      end
    end
  end
end
