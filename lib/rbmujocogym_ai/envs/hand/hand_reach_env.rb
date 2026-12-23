# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Opuszka kciuka ma się zetknąć z opuszką wylosowanego palca.
    class HandReachEnv < HandEnv
      FINGERTIPS = %w[robot0:S_fftip robot0:S_mftip robot0:S_rftip robot0:S_lftip robot0:S_thtip].freeze
      THUMB = FINGERTIPS.size - 1
      INITIAL_QPOS = {
        'robot0:WRJ1' => -0.16514339750464327, 'robot0:WRJ0' => -0.31973286565062153,
        'robot0:FFJ3' => 0.14340512546557435, 'robot0:FFJ2' => 0.32028208333591573,
        'robot0:FFJ1' => 0.7126053607727917, 'robot0:FFJ0' => 0.6705281001412586,
        'robot0:MFJ3' => 0.000246444303701037, 'robot0:MFJ2' => 0.3152655251085491,
        'robot0:MFJ1' => 0.7659800313729842, 'robot0:MFJ0' => 0.7323156897425923,
        'robot0:RFJ3' => 0.00038520700007378114, 'robot0:RFJ2' => 0.36743546201985233,
        'robot0:RFJ1' => 0.7119514095008576, 'robot0:RFJ0' => 0.6699446327514138,
        'robot0:LFJ4' => 0.0525442258033891, 'robot0:LFJ3' => -0.13615534724474673,
        'robot0:LFJ2' => 0.39872030433433003, 'robot0:LFJ1' => 0.7415570009679252,
        'robot0:LFJ0' => 0.704096378652974, 'robot0:THJ4' => 0.003673823825070126,
        'robot0:THJ3' => 0.5506291436028695, 'robot0:THJ2' => -0.014515151997119306,
        'robot0:THJ1' => -0.0015229223564485414, 'robot0:THJ0' => -0.7894883021600622
      }.freeze
      private_constant :FINGERTIPS, :THUMB, :INITIAL_QPOS

      def initialize(reward_type: 'sparse', distance_threshold: 0.01, relative_control: false,
                     initial_qpos: INITIAL_QPOS)
        super(model_path: RbMuJoCoGymAI.asset('hand', 'reach.xml'), reward_type: reward_type,
              distance_threshold: distance_threshold, relative_control: relative_control, initial_qpos: initial_qpos)
      end

      private

      def setup(initial_qpos)
        super
        @initial_goal = achieved_goal
        @palm = simulation.body_xpos('robot0:palm')
      end

      def prepare_image(data)
        super
        { 'target' => goal, 'finger' => achieved_goal }.each do |name, points|
          points.each_slice(3).with_index { |point, index| show_site(data, "#{name}#{index}", point) }
        end
      end

      def achieved_goal = FINGERTIPS.flat_map { |name| simulation.site_position(name) }
      def observation_values = simulation.robot_state.flatten + achieved_goal

      def sample_goal
        finger = np_random.choice((0...THUMB).to_a)
        meeting = Vec.add(Vec.add(@palm, [0.0, -0.09, 0.05]), np_random.normal(0.0, 0.005, size: 3))
        points = @initial_goal.each_slice(3).to_a
        # Opuszki zatrzymują się 5 mm przed punktem spotkania, więc na siebie nie nachodzą.
        [THUMB, finger].each do |index|
          direction = Vec.normalize(Vec.sub(meeting, points[index]))
          points[index] = Vec.sub(meeting, Vec.scale(direction, 0.005))
        end
        np_random.uniform < 0.1 ? @initial_goal.dup : points.flatten
      end
    end
  end
end
