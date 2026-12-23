# frozen_string_literal: true

module RbMuJoCoGymAI
  module TorchRL
    # Jedno środowisko jako GymLikeEnv z gema rbtorchrl_ai, z obrazem dla PixelRenderTransform. Tworzy je TorchRL.wrap.
    class Single < RbTorchRLAI::Envs::GymLikeEnv
      include Pictures

      private

      def picture_sources = [source]
    end
  end
end
