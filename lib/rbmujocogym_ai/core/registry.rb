# frozen_string_literal: true

module RbMuJoCoGymAI
  # Opis zarejestrowanego środowiska.
  EnvSpec = Struct.new(:id, :entry_point, :max_episode_steps, :kwargs, keyword_init: true)

  # Rejestr środowisk o identyfikatorach takich jak w Gymnasium-Robotics.
  module Registry
    @specs = {}

    module_function

    def register(id, entry_point, max_episode_steps: nil, **kwargs)
      @specs[id] = EnvSpec.new(id: id, entry_point: entry_point, max_episode_steps: max_episode_steps,
                               kwargs: kwargs.freeze).freeze
    end

    def spec(id)
      @specs.fetch(id) { raise UnknownEnvironmentError, "Unknown environment #{id}#{hint(id)}" }
    end

    def ids = @specs.keys.sort

    def hint(id)
      name = id.to_s.sub(/-v\d+\z/, '')
      similar = ids.select { |known| known.sub(/-v\d+\z/, '') == name }
      similar.empty? ? ', see RbMuJoCoGymAI.env_ids' : ", available: #{similar.join(', ')}"
    end
    private_class_method :hint
  end

  module_function

  # Tworzy środowisko z rejestru. kwargs zastępują zarejestrowane opcje, np. reward_type: 'dense'.
  # max_episode_steps: false wyłącza limit kroków. Opcje obrazu, np. render_mode: 'rgb_array', opisuje
  # Rendering::Options. Z render_mode: 'human' każdy reset i step rysuje klatkę w oknie.
  def make(id, max_episode_steps: nil, **kwargs)
    spec = Registry.spec(id)
    kwargs = spec.kwargs.merge(kwargs)
    # Własne środowiska bez modułu Renderable dostają wszystkie opcje bez zmian.
    names = spec.entry_point.include?(Rendering::Renderable) ? Rendering::Options::NAMES : []
    rendering = Rendering::Options.new(**kwargs.slice(*names))
    env = spec.entry_point.new(**kwargs.except(*names))
    env.spec = spec
    env.rendering = rendering if names.any?
    env = Wrappers::HumanRendering.new(env) if rendering.render_mode == 'human'
    limit = max_episode_steps.nil? ? spec.max_episode_steps : max_episode_steps
    limit ? Wrappers::TimeLimit.new(env, max_episode_steps: limit) : env
  end

  # Środowisko wielu agentów: make_multi_agent('Ant', '4x2', agent_obsk: 1). Opcje opisuje Envs::MultiAgentEnv.
  def make_multi_agent(scenario, agent_conf = nil, **options)
    Envs::MultiAgentEnv.new(scenario, agent_conf, **options)
  end

  # Dodaje własne środowisko: register('MyEnv-v0', MyEnv, max_episode_steps: 100, opcja: 1).
  def register(id, entry_point, **options) = Registry.register(id, entry_point, **options)

  # Identyfikatory wszystkich środowisk.
  def env_ids = Registry.ids
end
