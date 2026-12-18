# frozen_string_literal: true

# The ontology namespace and the graph base are deployment settings
# (ONTOLOGY_NAMESPACE, GRAPH_BASE_URI in app/controllers/configuration.rb),
# so the engine works for any institution's ontology. Their CBGP values may
# appear only there, as defaults, and in comments.
RSpec.describe 'no hard-coded namespaces in the code' do
  root = File.expand_path('..', __dir__)
  files = Dir.glob(File.join(root, '{lib,app}/**/*.{rb,erb}'))
             .reject { |f| f.include?('/ADCAPP/') || f.end_with?('app/controllers/configuration.rb') }

  it 'reads the namespaces from the configuration' do
    expect(ONTOLOGY_NAMESPACE).to end_with('#')
    expect(BASE_URI).to end_with('/')
    expect(PREFIXES).to include("PREFIX cbgp: <#{ONTOLOGY_NAMESPACE}>")
  end

  it 'names neither namespace anywhere else in lib/ or app/, outside comments' do
    offending = files.flat_map do |f|
      File.readlines(f).each_with_index.filter_map do |line, i|
        code = line.sub(/\s#(?!\{).*$/, '').sub(/\A\s*#.*$/, '').sub(/<%#.*?%>/, '')
        next unless code.include?('w3id.org/CBGP-App') || code.include?('admin.cbgp.upm.es/graphs')

        "#{f.delete_prefix("#{root}/")}:#{i + 1}"
      end
    end
    expect(offending).to be_empty
  end
end
