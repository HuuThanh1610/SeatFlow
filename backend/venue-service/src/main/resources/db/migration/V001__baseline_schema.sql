-- SeatFlow Venue Service — venue_db (Database Design v2.1.0)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE venues (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(200) NOT NULL,
    address_line TEXT,
    city VARCHAR(120),
    country_code CHAR(2),
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','INACTIVE')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE venue_layout_versions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    venue_id UUID NOT NULL REFERENCES venues(id) ON DELETE RESTRICT,
    version_number INTEGER NOT NULL CHECK (version_number > 0),
    status VARCHAR(20) NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','PUBLISHED','RETIRED')),
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (venue_id, version_number),
    UNIQUE (id, venue_id)
);

CREATE TABLE venue_sections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    layout_version_id UUID NOT NULL REFERENCES venue_layout_versions(id) ON DELETE CASCADE,
    code VARCHAR(60) NOT NULL,
    name VARCHAR(120) NOT NULL,
    display_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (layout_version_id, code),
    UNIQUE (id, layout_version_id)
);

CREATE TABLE venue_seats (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    layout_version_id UUID NOT NULL REFERENCES venue_layout_versions(id) ON DELETE CASCADE,
    section_id UUID NOT NULL,
    row_label VARCHAR(30) NOT NULL,
    seat_label VARCHAR(30) NOT NULL,
    x_position NUMERIC(10,3),
    y_position NUMERIC(10,3),
    is_sellable BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    FOREIGN KEY (section_id, layout_version_id)
        REFERENCES venue_sections(id, layout_version_id) ON DELETE RESTRICT,
    UNIQUE (layout_version_id, section_id, row_label, seat_label),
    UNIQUE (id, layout_version_id)
);
CREATE INDEX idx_venue_seats_section ON venue_seats(section_id);

CREATE TABLE venue_gates (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    venue_id UUID NOT NULL REFERENCES venues(id) ON DELETE CASCADE,
    code VARCHAR(60) NOT NULL,
    name VARCHAR(120) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE','INACTIVE')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (venue_id, code)
);
