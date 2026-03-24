-- macros/create_source_views.sql
-- Workaround for DuckDB v1.5.1 + sqlite_scanner bug:
-- ATTACH ... TYPE SQLITE corrupts block-comment (`/* ... */`) parsing in
-- subsequent queries on the same connection, breaking all dbt metadata comments.
-- Fix: use sqlite_scan() to create lightweight DuckDB views over the SQLite tables.
-- These views are recreated on every dbt run via on-run-start.

{% macro create_sqlite_source_views() %}

    {% set sqlite_path = '/app/databases/dtsulv5.sqlite' %}

    {% set tables = [
        'item',
        'familia',
        'class_item_ref',
        'saldo-estoq',
        'grup-estoque',
        'movto-estoq',
        'it-nota-fisc',
        'nota-fiscal',
        'ped-item',
        'ped-venda',
        'cliente',
        'fornecedor',
        'referencia',
        'ref-item'
    ] %}

    {% for tbl in tables %}
        {% set view_name = 'erp_' ~ tbl | replace('-', '_') %}
        {% set sql %}
            CREATE OR REPLACE VIEW main.{{ view_name }}
            AS SELECT * FROM sqlite_scan('{{ sqlite_path }}', '{{ tbl }}')
        {% endset %}
        {% do run_query(sql) %}
        {% do log('Created SQLite view: main.' ~ view_name ~ ' -> ' ~ tbl, info=true) %}
    {% endfor %}

{% endmacro %}
