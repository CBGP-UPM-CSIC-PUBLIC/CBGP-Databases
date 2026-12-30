# frozen_string_literal: true

require_relative '../records'

module Mcp
  module Tools
    class GetRecord < Mcp::Tool
      tool_name 'get_record'
      title "Get one record"
      summary "Read one record in full by form and record key, with cross-references resolved to readable labels."
      description <<~TEXT
        form and record_key come from search_records or linked_records. "references" gives, for each field that holds
        another record's identifier (a project's PI is stored as a DNI), that record's form, record_key and label. found:false = no record
        holds that key: say the key is unknown; never invent a name.

        Example: get_record {"form":"member","record_key":"34c37c2f-e6ec-49ca-97d7-aab18e432f9a"}
      TEXT
      param :form, type: 'string', required: true, description: 'Form name'
      param :record_key, type: 'string', required: true, description: 'The record key (a UUID) returned by search_records or linked_records: the system-generated key in the record\'s IRI. Never a name, a CBGP ID or a DNI.'

      def self.run(args)
        ctx = Records::Context.new
        form = ctx.form!(args['form'])
        graph = ctx.graph_uri(form, args['record_key'])
        record = ctx.build_records(form, [graph]).first
        raise ToolError, "No #{form.name} record with record key '#{args['record_key']}'. Get record keys from search_records, not from other fields." unless record

        refs = ctx.references_for(form, record)
        record[:references] = refs unless refs.empty?
        record
      end
    end
  end
end
