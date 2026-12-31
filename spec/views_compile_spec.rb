# frozen_string_literal: true

require 'erb'

# The production image renders with plain ERB (see the Tilt.prefer line in
# spec_helper.rb), which refuses some templates that erubi accepts, e.g. a line
# break between "case" and its first "when". Every view is compiled here, so
# one that no page spec visits is covered too.
RSpec.describe 'views' do
  views_dir = File.expand_path('../app/views', __dir__)
  views = Dir[File.join(views_dir, '**/*.erb')].reject { |file| file.include?('/ADCAPP/') }

  it('finds the views') { expect(views).not_to be_empty }

  views.sort.each do |file|
    it "compiles #{file.delete_prefix("#{views_dir}/")} with plain ERB" do
      source = ERB.new(File.read(file, encoding: 'UTF-8'), trim_mode: '<>').src
      expect { RubyVM::InstructionSequence.compile("def view\n#{source}\nend") }.not_to raise_error
    end
  end
end
