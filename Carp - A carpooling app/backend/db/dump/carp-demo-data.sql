--
-- PostgreSQL database dump
--

\restrict cVa3hR1cSEeJnJIPtqmCEloiwh9CbBKVvO16RHcseeOHJOHjDKKt5W2JTHbFHJk

-- Dumped from database version 18.7
-- Dumped by pg_dump version 18.7

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ai_conversations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_conversations (
    id integer NOT NULL,
    rider_id integer NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_conversations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.ai_conversations ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ai_conversations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ai_messages; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_messages (
    id integer NOT NULL,
    conversation_id integer NOT NULL,
    sender text NOT NULL,
    text text NOT NULL,
    choices text[] DEFAULT '{}'::text[] NOT NULL,
    ride_id integer,
    request_key text,
    answers integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ai_messages_sender_check CHECK ((sender = ANY (ARRAY['rider'::text, 'assistant'::text])))
);


--
-- Name: ai_messages_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.ai_messages ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ai_messages_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ai_tool_calls; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ai_tool_calls (
    id integer NOT NULL,
    message_id integer NOT NULL,
    tool text NOT NULL,
    input jsonb,
    result jsonb NOT NULL,
    succeeded boolean NOT NULL,
    milliseconds integer NOT NULL,
    model text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ai_tool_calls_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.ai_tool_calls ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ai_tool_calls_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: driver_profiles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.driver_profiles (
    user_id integer NOT NULL,
    is_online boolean DEFAULT false NOT NULL
);


--
-- Name: location_aliases; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.location_aliases (
    alias text NOT NULL,
    location_id integer NOT NULL
);


--
-- Name: locations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.locations (
    id integer NOT NULL,
    name text NOT NULL,
    area text NOT NULL,
    city text NOT NULL,
    latitude double precision NOT NULL,
    longitude double precision NOT NULL
);


--
-- Name: locations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.locations ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.locations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ride_events; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ride_events (
    id integer NOT NULL,
    ride_id integer NOT NULL,
    from_status text,
    to_status text NOT NULL,
    changed_by integer,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: ride_events_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.ride_events ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.ride_events_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: rides; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.rides (
    id integer NOT NULL,
    rider_id integer NOT NULL,
    driver_id integer,
    vehicle_id integer,
    pickup_id integer NOT NULL,
    dropoff_id integer NOT NULL,
    pickup_at timestamp with time zone NOT NULL,
    passengers integer NOT NULL,
    vehicle_type text NOT NULL,
    distance_km numeric(5,1) NOT NULL,
    estimated_fare integer NOT NULL,
    final_fare integer,
    commission integer,
    cancel_fee integer DEFAULT 0 NOT NULL,
    status text DEFAULT 'requested'::text NOT NULL,
    booked_by text NOT NULL,
    request_key text NOT NULL,
    cancel_reason text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT rides_booked_by_check CHECK ((booked_by = ANY (ARRAY['form'::text, 'ai'::text]))),
    CONSTRAINT rides_cancel_fee_check CHECK ((cancel_fee >= 0)),
    CONSTRAINT rides_commission_check CHECK ((commission >= 0)),
    CONSTRAINT rides_different_places CHECK ((pickup_id <> dropoff_id)),
    CONSTRAINT rides_distance_km_check CHECK ((distance_km > (0)::numeric)),
    CONSTRAINT rides_estimated_fare_check CHECK ((estimated_fare >= 0)),
    CONSTRAINT rides_final_fare CHECK (((status = 'completed'::text) = (final_fare IS NOT NULL))),
    CONSTRAINT rides_final_fare_check CHECK ((final_fare >= 0)),
    CONSTRAINT rides_need_driver CHECK (((status = ANY (ARRAY['requested'::text, 'cancelled'::text])) OR (driver_id IS NOT NULL))),
    CONSTRAINT rides_passengers_check CHECK ((passengers >= 1)),
    CONSTRAINT rides_status_check CHECK ((status = ANY (ARRAY['requested'::text, 'accepted'::text, 'started'::text, 'completed'::text, 'cancelled'::text]))),
    CONSTRAINT rides_vehicle_type_check CHECK ((vehicle_type = ANY (ARRAY['car'::text, 'bike'::text])))
);


--
-- Name: rides_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.rides ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.rides_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version text NOT NULL,
    applied_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sessions (
    id integer NOT NULL,
    user_id integer NOT NULL,
    token_hash text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone NOT NULL
);


--
-- Name: sessions_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.sessions ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.sessions_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: users; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.users (
    id integer NOT NULL,
    full_name text NOT NULL,
    email text NOT NULL,
    phone text NOT NULL,
    password_hash text NOT NULL,
    role text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT users_email_check CHECK ((email = lower(email))),
    CONSTRAINT users_role_check CHECK ((role = ANY (ARRAY['rider'::text, 'driver'::text, 'admin'::text])))
);


--
-- Name: users_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.users ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.users_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: vehicles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.vehicles (
    id integer NOT NULL,
    driver_id integer NOT NULL,
    type text NOT NULL,
    model text NOT NULL,
    color text NOT NULL,
    plate text NOT NULL,
    seats integer NOT NULL,
    CONSTRAINT vehicles_seats_check CHECK ((seats >= 1)),
    CONSTRAINT vehicles_type_check CHECK ((type = ANY (ARRAY['car'::text, 'bike'::text])))
);


--
-- Name: vehicles_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.vehicles ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.vehicles_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Data for Name: ai_conversations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ai_conversations (id, rider_id, created_at) FROM stdin;
\.


--
-- Data for Name: ai_messages; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ai_messages (id, conversation_id, sender, text, choices, ride_id, request_key, answers, created_at) FROM stdin;
\.


--
-- Data for Name: ai_tool_calls; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ai_tool_calls (id, message_id, tool, input, result, succeeded, milliseconds, model, created_at) FROM stdin;
\.


--
-- Data for Name: driver_profiles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.driver_profiles (user_id, is_online) FROM stdin;
26	t
27	t
28	t
29	t
30	t
31	t
32	t
33	f
34	t
35	f
\.


--
-- Data for Name: location_aliases; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.location_aliases (alias, location_id) FROM stdin;
super market	1
supermarket	1
jinnah super	2
jinnah super market	2
ayub market	3
tariq market	4
e-11 markaz	6
melody	8
melody market	8
melody food park	8
sitara market	9
sitara	9
karachi company	11
g-13 markaz	14
multi gardens	22
multi garden	22
jinnah avenue	23
aabpara	24
abpara	24
aabpara chowk	24
kohsar	25
comsats	26
cui	26
ciit	26
comsats university islamabad	26
comsats park road	26
nust university	27
h-12	27
national university of sciences and technology	27
qau	28
quaid e azam university	28
quaid i azam	28
quaid e azam	28
iiui	29
islamic university	29
h-10	29
bahria uni	30
e-8	30
air uni	31
e-9	31
fast	32
fast nuces	32
nuces	32
h-11	32
numl university	33
national university of modern languages	33
h-9	33
aiou	34
open university	34
allama iqbal university	34
pims	35
shifa	36
shifa hospital	36
polyclinic	37
poly clinic	37
centaurus	38
the centaurus	38
safa gold	39
safa mall	39
giga	40
gigamall	40
faisal masjid	41
shah faisal masjid	41
shah faisal mosque	41
f-9 park	42
fatima jinnah park	42
daman koh	43
saidpur	44
zoo	45
marghazar zoo	45
chiriya ghar	45
monument	46
shakarparian	46
lok virsa	47
lake view	48
rawal lake	48
rawal dam	48
noorpur shahan	49
enclave	50
embassy	50
pak secretariat	51
parliament	51
parliament house	51
red zone	51
constitution avenue	51
convention center	52
jinnah convention centre	52
serena	53
zero point interchange	54
rawal dam chowk	55
airport	56
islamabad airport	56
new airport	56
faizabad interchange	57
faizabad adda	57
golra more	58
golra mod	58
tarnol phatak	59
tarlai kalan	61
tramri	62
taramri	62
taramri chowk	62
barakahu	63
bara kahu	63
banigala	64
ghouri town	65
ghauri	65
koral	66
gulberg	67
gulberg islamabad	67
pwd	68
pwd colony	68
dha	69
dha 2	69
defence phase 2	69
bahria phase 4	70
civic center	70
civic centre	70
bahria phase 7	71
bahria phase 8	72
sadar	73
saddar pindi	73
pindi saddar	73
saddar rawalpindi	73
raja bazar	74
commercial	75
sixth road	77
railway station	78
pindi station	78
train station	78
pir wadhai	79
pirwadhai	79
pirwadhai adda	79
cricket stadium	80
pindi stadium	80
stadium	80
ayub park	81
scheme 3	82
chaklala	82
\.


--
-- Data for Name: locations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.locations (id, name, area, city, latitude, longitude) FROM stdin;
1	F-6 Markaz	F-6	Islamabad	33.7296	73.0764
2	F-7 Markaz	F-7	Islamabad	33.7187	73.0545
3	F-8 Markaz	F-8	Islamabad	33.7115	73.0396
4	F-10 Markaz	F-10	Islamabad	33.6959	73.0125
5	F-11 Markaz	F-11	Islamabad	33.6845	72.9887
6	E-11	E-11	Islamabad	33.6972	72.9766
7	D-12 Markaz	D-12	Islamabad	33.7018	72.9486
8	G-6 Markaz (Melody)	G-6	Islamabad	33.7168	73.0846
9	G-7 Markaz (Sitara Market)	G-7	Islamabad	33.7063	73.0686
10	G-8 Markaz	G-8	Islamabad	33.6976	73.0496
11	G-9 Markaz (Karachi Company)	G-9	Islamabad	33.6893	73.0325
12	G-10 Markaz	G-10	Islamabad	33.6767	73.0145
13	G-11 Markaz	G-11	Islamabad	33.6688	72.9989
14	G-13	G-13	Islamabad	33.6503	72.9633
15	G-14	G-14	Islamabad	33.6419	72.9475
16	G-15 Markaz	G-15	Islamabad	33.6317	72.9241
17	H-13	H-13	Islamabad	33.6367	72.9755
18	I-8 Markaz	I-8	Islamabad	33.6679	73.0745
19	I-9 Markaz	I-9	Islamabad	33.6577	73.058
20	I-10 Markaz	I-10	Islamabad	33.6477	73.039
21	I-14	I-14	Islamabad	33.6116	72.9674
22	B-17 (Multi Gardens)	B-17	Islamabad	33.6904	72.8286
23	Blue Area	Blue Area	Islamabad	33.7128	73.063
24	Aabpara Market	Aabpara	Islamabad	33.707	73.0872
25	Kohsar Market	Kohsar	Islamabad	33.7356	73.0783
26	COMSATS University	Park Road	Islamabad	33.6498	73.1549
27	NUST	Srinagar Highway	Islamabad	33.6448	72.9918
28	Quaid-i-Azam University	University Road	Islamabad	33.7458	73.1385
29	International Islamic University	Srinagar Highway	Islamabad	33.6636	73.0266
30	Bahria University	Shangrila Road	Islamabad	33.7156	73.0289
31	Air University	Service Road	Islamabad	33.7139	73.0259
32	FAST University	A.K. Brohi Road	Islamabad	33.6565	73.0164
33	NUML	Khayaban-e-Johar	Islamabad	33.6671	73.0507
34	Allama Iqbal Open University	H-8	Islamabad	33.6824	73.0547
35	PIMS Hospital	Ibn-e-Sina Road	Islamabad	33.7023	73.0525
36	Shifa International Hospital	H-8	Islamabad	33.6759	73.0665
37	Polyclinic Hospital	Blue Area	Islamabad	33.7211	73.0828
38	Centaurus Mall	Blue Area	Islamabad	33.7079	73.0499
39	Safa Gold Mall	Jinnah Super	Islamabad	33.7205	73.0555
40	Giga Mall	G.T. Road	Islamabad	33.5218	73.1557
41	Faisal Mosque	Margalla Hills	Islamabad	33.73	73.0373
42	Fatima Jinnah Park (F-9 Park)	F-9	Islamabad	33.7016	73.0221
43	Daman-e-Koh	Margalla Hills	Islamabad	33.7393	73.0556
44	Saidpur Village	Margalla Hills	Islamabad	33.7425	73.068
45	Islamabad Zoo	Margalla Hills	Islamabad	33.7336	73.0584
46	Pakistan Monument	Shakarparian	Islamabad	33.6932	73.0686
47	Lok Virsa Museum	Shakarparian	Islamabad	33.6886	73.0726
48	Lake View Park	Rawal Lake	Islamabad	33.7164	73.1292
49	Bari Imam	Noorpur Shahan	Islamabad	33.7434	73.1094
50	Diplomatic Enclave	G-5	Islamabad	33.7236	73.1118
51	Secretariat	Red Zone	Islamabad	33.7347	73.0926
52	Convention Centre	Red Zone	Islamabad	33.7134	73.1054
53	Serena Hotel	Red Zone	Islamabad	33.7153	73.1018
54	Zero Point	Islamabad Expressway	Islamabad	33.6943	73.0654
55	Rawal Chowk	Murree Road	Islamabad	33.689	73.1104
56	Islamabad International Airport	Fateh Jang Road	Islamabad	33.5515	72.8256
57	Faizabad	Murree Road	Islamabad	33.6622	73.0834
58	Golra Mor	G.T. Road	Islamabad	33.6248	72.9715
59	Tarnol	G.T. Road	Islamabad	33.6509	72.9104
60	Chak Shahzad	Park Road	Islamabad	33.6643	73.14
61	Tarlai	Lehtrar Road	Islamabad	33.6412	73.1536
62	Tramri Chowk	Lehtrar Road	Islamabad	33.6427	73.1601
63	Bhara Kahu	Murree Road	Islamabad	33.7381	73.1855
64	Bani Gala	Bani Gala	Islamabad	33.7101	73.1536
65	Ghauri Town	Islamabad Expressway	Islamabad	33.6225	73.1433
66	Koral Chowk	Islamabad Expressway	Islamabad	33.6056	73.1312
67	Gulberg Greens	Islamabad Expressway	Islamabad	33.6077	73.1673
68	PWD Housing Society	Islamabad Expressway	Islamabad	33.5713	73.1448
69	DHA Phase 2	G.T. Road	Islamabad	33.5273	73.1606
70	Bahria Town Phase 4	Bahria Town	Rawalpindi	33.543	73.1216
71	Bahria Town Phase 7	Bahria Town	Rawalpindi	33.5308	73.118
72	Bahria Town Phase 8	Bahria Town	Rawalpindi	33.5013	73.0873
73	Saddar	Rawalpindi Cantt	Rawalpindi	33.5954	73.0512
74	Raja Bazaar	Old City	Rawalpindi	33.6123	73.0563
75	Commercial Market	Satellite Town	Rawalpindi	33.6375	73.0708
76	Committee Chowk	Murree Road	Rawalpindi	33.6139	73.0652
77	6th Road	Satellite Town	Rawalpindi	33.6419	73.0768
78	Rawalpindi Railway Station	Saddar	Rawalpindi	33.6053	73.0455
79	Pir Wadhai Bus Terminal	Pir Wadhai	Rawalpindi	33.6322	73.0394
80	Rawalpindi Cricket Stadium	Murree Road	Rawalpindi	33.6515	73.0759
81	Ayub National Park	Morgah	Rawalpindi	33.5706	73.0857
82	Chaklala Scheme 3	Chaklala	Rawalpindi	33.5879	73.0872
\.


--
-- Data for Name: ride_events; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ride_events (id, ride_id, from_status, to_status, changed_by, created_at) FROM stdin;
1	1	\N	requested	2	2026-11-01 01:29:00+05
2	1	requested	accepted	35	2026-11-01 01:51:37.855+05
3	1	accepted	started	35	2026-11-01 07:53:00+05
4	1	started	completed	35	2026-11-01 08:45:08.571+05
5	2	\N	requested	15	2026-11-01 03:56:00+05
6	2	requested	cancelled	15	2026-11-01 10:09:58.119+05
7	3	\N	requested	15	2026-11-01 06:42:00+05
8	3	requested	accepted	31	2026-11-01 07:59:24.535+05
9	3	accepted	started	31	2026-11-01 09:41:00+05
10	3	started	completed	31	2026-11-01 10:11:08.571+05
11	4	\N	requested	9	2026-11-01 15:13:00+05
12	4	requested	accepted	29	2026-11-01 15:47:19.316+05
13	4	accepted	started	29	2026-11-01 17:44:00+05
14	4	started	completed	29	2026-11-01 18:21:00+05
15	5	\N	requested	2	2026-11-02 05:20:00+05
16	5	requested	cancelled	\N	2026-11-02 07:40:00+05
17	6	\N	requested	2	2026-11-02 23:04:00+05
18	6	requested	accepted	34	2026-11-03 03:38:13.303+05
19	6	accepted	started	34	2026-11-03 10:59:00+05
20	6	started	completed	34	2026-11-03 11:30:00+05
21	7	\N	requested	15	2026-11-03 00:29:00+05
22	7	requested	accepted	35	2026-11-03 04:17:29.656+05
23	7	accepted	started	35	2026-11-03 15:05:00+05
24	7	started	completed	35	2026-11-03 15:48:25.714+05
25	8	\N	requested	7	2026-11-03 04:45:00+05
26	8	requested	accepted	30	2026-11-03 06:42:46.534+05
27	8	accepted	started	30	2026-11-03 10:12:00+05
28	8	started	completed	30	2026-11-03 11:04:08.571+05
29	9	\N	requested	6	2026-11-03 20:17:00+05
30	9	requested	accepted	28	2026-11-03 21:09:01.876+05
31	9	accepted	started	28	2026-11-04 07:13:00+05
32	9	started	completed	28	2026-11-04 07:43:17.142+05
33	10	\N	requested	10	2026-11-04 06:48:00+05
34	10	requested	cancelled	\N	2026-11-04 11:55:00+05
35	11	\N	requested	12	2026-11-05 03:01:00+05
36	11	requested	accepted	30	2026-11-05 04:12:24.689+05
37	11	accepted	started	30	2026-11-05 18:00:00+05
38	11	started	completed	30	2026-11-05 18:18:08.571+05
39	12	\N	requested	1	2026-11-05 03:30:00+05
40	12	requested	cancelled	1	2026-11-05 05:36:19.662+05
41	13	\N	requested	4	2026-11-05 08:16:00+05
42	13	requested	accepted	32	2026-11-05 11:29:03.773+05
43	13	accepted	started	32	2026-11-05 21:13:00+05
44	13	started	completed	32	2026-11-05 21:37:08.571+05
45	14	\N	requested	12	2026-11-05 16:38:00+05
46	14	requested	accepted	30	2026-11-05 21:46:26.395+05
47	14	accepted	started	30	2026-11-06 07:05:00+05
48	14	started	completed	30	2026-11-06 07:25:34.285+05
49	15	\N	requested	22	2026-11-06 00:49:00+05
50	15	requested	accepted	35	2026-11-06 01:54:34+05
51	15	accepted	started	35	2026-11-06 07:46:00+05
52	15	started	completed	35	2026-11-06 08:46:30+05
53	16	\N	requested	2	2026-11-06 00:54:00+05
54	16	requested	accepted	32	2026-11-06 03:39:49.235+05
55	16	accepted	started	32	2026-11-06 15:15:00+05
56	16	started	completed	32	2026-11-06 15:48:47.142+05
57	17	\N	requested	2	2026-11-06 02:33:00+05
58	17	requested	cancelled	2	2026-11-06 09:44:34.992+05
59	18	\N	requested	18	2026-11-06 11:28:00+05
60	18	requested	accepted	31	2026-11-06 12:32:55.727+05
61	18	accepted	started	31	2026-11-06 18:32:00+05
62	18	started	completed	31	2026-11-06 19:00:30+05
63	19	\N	requested	2	2026-11-06 12:27:00+05
64	19	requested	accepted	28	2026-11-06 14:26:49.287+05
65	19	accepted	started	28	2026-11-06 18:23:00+05
66	19	started	completed	28	2026-11-06 20:05:12.857+05
67	20	\N	requested	1	2026-11-06 21:00:00+05
68	20	requested	accepted	28	2026-11-07 01:09:21.953+05
69	20	accepted	started	28	2026-11-07 10:47:00+05
70	20	started	completed	28	2026-11-07 12:01:12.857+05
71	21	\N	requested	10	2026-11-07 01:25:00+05
72	21	requested	accepted	30	2026-11-07 05:14:44.925+05
73	21	accepted	started	30	2026-11-07 15:26:00+05
74	21	started	completed	30	2026-11-07 16:11:25.714+05
75	22	\N	requested	21	2026-11-07 05:59:00+05
76	22	requested	accepted	29	2026-11-07 06:26:45.631+05
77	22	accepted	started	29	2026-11-07 09:19:00+05
78	22	started	completed	29	2026-11-07 10:09:21.428+05
79	23	\N	requested	25	2026-11-09 03:17:00+05
80	23	requested	accepted	33	2026-11-09 05:44:52.704+05
81	23	accepted	started	33	2026-11-09 10:42:00+05
82	23	started	completed	33	2026-11-09 11:41:47.142+05
83	24	\N	requested	2	2026-11-09 05:59:00+05
84	24	requested	cancelled	\N	2026-11-09 10:05:00+05
85	25	\N	requested	24	2026-11-09 07:52:00+05
86	25	requested	accepted	30	2026-11-09 09:12:39.704+05
87	25	accepted	started	30	2026-11-09 11:43:00+05
88	25	started	completed	30	2026-11-09 12:42:38.571+05
89	26	\N	requested	1	2026-11-09 20:16:00+05
90	26	requested	accepted	26	2026-11-10 00:18:01.848+05
91	26	accepted	started	26	2026-11-10 10:45:00+05
92	26	started	completed	26	2026-11-10 12:05:42.857+05
93	27	\N	requested	15	2026-11-09 20:23:00+05
94	27	requested	accepted	34	2026-11-10 00:44:29.856+05
95	27	accepted	started	34	2026-11-10 10:30:00+05
96	27	started	completed	34	2026-11-10 10:56:34.285+05
97	28	\N	requested	22	2026-11-09 22:01:00+05
98	28	requested	accepted	35	2026-11-10 01:27:30.263+05
99	28	accepted	started	35	2026-11-10 09:15:00+05
100	28	started	completed	35	2026-11-10 10:15:30+05
101	29	\N	requested	1	2026-11-10 04:30:00+05
102	29	requested	accepted	27	2026-11-10 10:04:29.542+05
103	29	accepted	started	27	2026-11-10 17:13:00+05
104	29	started	completed	27	2026-11-10 17:44:25.714+05
105	30	\N	requested	15	2026-11-10 04:53:00+05
106	30	requested	cancelled	15	2026-11-10 11:22:24.442+05
107	31	\N	requested	7	2026-11-10 05:30:00+05
108	31	requested	accepted	33	2026-11-10 05:58:47.7+05
109	31	accepted	started	33	2026-11-10 08:18:00+05
110	31	started	completed	33	2026-11-10 09:20:38.571+05
111	32	\N	requested	19	2026-11-10 09:56:00+05
112	32	requested	accepted	30	2026-11-10 10:36:52.634+05
113	32	accepted	started	30	2026-11-10 11:53:00+05
114	32	started	completed	30	2026-11-10 13:02:21.428+05
115	33	\N	requested	22	2026-11-10 20:50:00+05
116	33	requested	accepted	32	2026-11-10 20:52:48.561+05
117	33	accepted	started	32	2026-11-10 21:27:00+05
118	33	started	completed	32	2026-11-10 22:09:08.571+05
119	34	\N	requested	10	2026-11-11 09:13:00+05
120	34	requested	cancelled	10	2026-11-11 09:54:43.162+05
121	35	\N	requested	21	2026-11-11 16:53:00+05
122	35	requested	cancelled	21	2026-11-11 17:53:09.53+05
123	36	\N	requested	3	2026-11-12 02:32:00+05
124	36	requested	accepted	33	2026-11-12 06:11:16.249+05
125	36	accepted	started	33	2026-11-12 11:43:00+05
126	36	started	completed	33	2026-11-12 12:43:55.714+05
127	37	\N	requested	12	2026-11-12 09:28:00+05
128	37	requested	accepted	34	2026-11-12 09:37:18.905+05
129	37	accepted	started	34	2026-11-12 11:38:00+05
130	37	started	completed	34	2026-11-12 12:10:08.571+05
131	38	\N	requested	2	2026-11-12 10:41:00+05
132	38	requested	cancelled	2	2026-11-12 15:03:59.466+05
133	39	\N	requested	21	2026-11-12 11:09:00+05
134	39	requested	accepted	34	2026-11-12 15:26:32.736+05
135	39	accepted	started	34	2026-11-12 21:08:00+05
136	39	started	completed	34	2026-11-12 21:39:08.571+05
137	40	\N	requested	13	2026-11-13 06:06:00+05
138	40	requested	accepted	32	2026-11-13 07:18:59.035+05
139	40	accepted	started	32	2026-11-13 08:50:00+05
140	40	started	completed	32	2026-11-13 09:28:00+05
141	41	\N	requested	1	2026-11-13 13:45:00+05
142	41	requested	cancelled	1	2026-11-13 17:56:38.256+05
143	42	\N	requested	2	2026-11-13 19:52:00+05
144	42	requested	cancelled	\N	2026-11-14 10:25:00+05
145	43	\N	requested	16	2026-11-14 17:18:00+05
146	43	requested	accepted	31	2026-11-14 18:54:33.359+05
147	43	accepted	started	31	2026-11-14 21:09:00+05
148	43	started	completed	31	2026-11-14 21:28:30+05
149	44	\N	requested	3	2026-11-15 01:51:00+05
150	44	requested	accepted	35	2026-11-15 04:16:37.174+05
151	44	accepted	started	35	2026-11-15 09:47:00+05
152	44	started	completed	35	2026-11-15 10:30:25.714+05
153	45	\N	requested	23	2026-11-15 06:37:00+05
154	45	requested	cancelled	\N	2026-11-15 20:00:00+05
155	46	\N	requested	25	2026-11-15 06:54:00+05
156	46	requested	accepted	33	2026-11-15 07:06:50.36+05
157	46	accepted	started	33	2026-11-15 07:52:00+05
158	46	started	completed	33	2026-11-15 08:54:38.571+05
159	47	\N	requested	17	2026-11-15 16:23:00+05
160	47	requested	accepted	26	2026-11-15 17:07:32.087+05
161	47	accepted	started	26	2026-11-15 18:56:00+05
162	47	started	completed	26	2026-11-15 19:34:08.571+05
163	48	\N	requested	23	2026-11-15 22:59:00+05
164	48	requested	accepted	30	2026-11-15 23:39:53.161+05
165	48	accepted	started	30	2026-11-16 11:00:00+05
166	48	started	completed	30	2026-11-16 11:37:38.571+05
167	49	\N	requested	18	2026-11-16 06:57:00+05
168	49	requested	accepted	29	2026-11-16 11:25:58.486+05
169	49	accepted	started	29	2026-11-16 21:18:00+05
170	49	started	completed	29	2026-11-16 22:17:51.428+05
171	50	\N	requested	18	2026-11-16 08:24:00+05
172	50	requested	accepted	26	2026-11-16 09:36:22.558+05
173	50	accepted	started	26	2026-11-16 11:42:00+05
174	50	started	completed	26	2026-11-16 12:19:42.857+05
175	51	\N	requested	7	2026-11-16 15:57:00+05
176	51	requested	cancelled	7	2026-11-16 18:39:15.901+05
177	52	\N	requested	9	2026-11-16 20:07:00+05
178	52	requested	accepted	32	2026-11-16 22:52:23.743+05
179	52	accepted	started	32	2026-11-17 08:56:00+05
180	52	started	completed	32	2026-11-17 10:04:55.714+05
181	53	\N	requested	19	2026-11-17 05:45:00+05
182	53	requested	accepted	28	2026-11-17 10:54:40.317+05
183	53	accepted	started	28	2026-11-17 20:31:00+05
184	53	started	completed	28	2026-11-17 21:05:00+05
185	54	\N	requested	1	2026-11-17 07:03:00+05
186	54	requested	accepted	30	2026-11-17 07:13:38.066+05
187	54	accepted	started	30	2026-11-17 08:20:00+05
188	54	started	completed	30	2026-11-17 09:07:08.571+05
189	55	\N	requested	1	2026-11-17 10:55:00+05
190	55	requested	cancelled	1	2026-11-17 13:41:45.214+05
191	56	\N	requested	1	2026-11-18 01:11:00+05
192	56	requested	accepted	33	2026-11-18 05:02:31.11+05
193	56	accepted	started	33	2026-11-18 10:04:00+05
194	56	started	completed	33	2026-11-18 10:51:08.571+05
195	57	\N	requested	2	2026-11-18 20:59:00+05
196	57	requested	accepted	29	2026-11-19 00:49:14.347+05
197	57	accepted	started	29	2026-11-19 09:23:00+05
198	57	started	completed	29	2026-11-19 09:48:34.285+05
199	58	\N	requested	13	2026-11-18 23:53:00+05
200	58	requested	accepted	29	2026-11-19 03:18:25.24+05
201	58	accepted	started	29	2026-11-19 11:38:00+05
202	58	started	completed	29	2026-11-19 12:04:30+05
203	59	\N	requested	9	2026-11-19 03:41:00+05
204	59	requested	accepted	32	2026-11-19 06:33:38.435+05
205	59	accepted	started	32	2026-11-19 15:19:00+05
206	59	started	completed	32	2026-11-19 15:40:55.714+05
207	60	\N	requested	2	2026-11-19 05:54:00+05
208	60	requested	cancelled	2	2026-11-19 09:09:39.728+05
209	61	\N	requested	1	2026-11-20 01:27:00+05
210	61	requested	accepted	29	2026-11-20 03:46:27.105+05
211	61	accepted	started	29	2026-11-20 08:58:00+05
212	61	started	completed	29	2026-11-20 09:39:21.428+05
213	62	\N	requested	1	2026-11-20 04:52:00+05
214	62	requested	cancelled	1	2026-11-20 12:57:04.59+05
215	63	\N	requested	14	2026-11-20 05:47:00+05
216	63	requested	cancelled	14	2026-11-20 06:35:10.64+05
217	64	\N	requested	2	2026-11-20 10:36:00+05
218	64	requested	accepted	27	2026-11-20 14:29:53.225+05
219	64	accepted	started	27	2026-11-20 21:16:00+05
220	64	started	completed	27	2026-11-20 21:44:04.285+05
221	65	\N	requested	18	2026-11-20 23:19:00+05
222	65	requested	cancelled	18	2026-11-21 03:18:04.623+05
223	66	\N	requested	2	2026-11-20 23:45:00+05
224	66	requested	accepted	27	2026-11-21 02:40:39.755+05
225	66	accepted	started	27	2026-11-21 09:13:00+05
226	66	started	completed	27	2026-11-21 09:45:21.428+05
227	67	\N	requested	15	2026-11-21 02:24:00+05
228	67	requested	cancelled	15	2026-11-21 04:25:17.635+05
229	68	\N	requested	1	2026-11-21 02:31:00+05
230	68	requested	accepted	35	2026-11-21 02:54:44.766+05
231	68	accepted	started	35	2026-11-21 10:05:00+05
232	68	started	completed	35	2026-11-21 10:35:30+05
233	69	\N	requested	20	2026-11-21 09:28:00+05
234	69	requested	accepted	30	2026-11-21 09:38:52.177+05
235	69	accepted	started	30	2026-11-21 10:04:00+05
236	69	started	completed	30	2026-11-21 11:11:34.285+05
237	70	\N	requested	13	2026-11-22 04:45:00+05
238	70	requested	accepted	33	2026-11-22 06:22:50.989+05
239	70	accepted	started	33	2026-11-22 11:00:00+05
240	70	started	completed	33	2026-11-22 11:40:51.428+05
241	71	\N	requested	22	2026-11-22 07:46:00+05
242	71	requested	cancelled	22	2026-11-22 11:21:43.962+05
243	72	\N	requested	3	2026-11-22 08:22:00+05
244	72	requested	accepted	34	2026-11-22 08:56:34.3+05
245	72	accepted	started	34	2026-11-22 11:40:00+05
246	72	started	completed	34	2026-11-22 11:58:34.285+05
247	73	\N	requested	2	2026-11-22 23:50:00+05
248	73	requested	accepted	27	2026-11-23 01:09:03.31+05
249	73	accepted	started	27	2026-11-23 06:58:00+05
250	73	started	completed	27	2026-11-23 07:03:08.571+05
251	74	\N	requested	23	2026-11-23 02:36:00+05
252	74	requested	cancelled	23	2026-11-23 07:43:40.285+05
253	75	\N	requested	1	2026-11-24 04:42:00+05
254	75	requested	accepted	26	2026-11-24 05:24:33.35+05
255	75	accepted	started	26	2026-11-24 07:48:00+05
256	75	started	completed	26	2026-11-24 08:06:38.571+05
257	76	\N	requested	7	2026-11-24 04:45:00+05
258	76	requested	accepted	30	2026-11-24 05:53:30.929+05
259	76	accepted	started	30	2026-11-24 08:39:00+05
260	76	started	completed	30	2026-11-24 09:24:08.571+05
261	77	\N	requested	8	2026-11-24 07:55:00+05
262	77	requested	accepted	26	2026-11-24 09:00:53.572+05
263	77	accepted	started	26	2026-11-24 17:41:00+05
264	77	started	completed	26	2026-11-24 18:05:30+05
265	78	\N	requested	19	2026-11-24 12:31:00+05
266	78	requested	accepted	33	2026-11-24 13:31:36.429+05
267	78	accepted	started	33	2026-11-24 19:08:00+05
268	78	started	completed	33	2026-11-24 19:43:25.714+05
269	79	\N	requested	7	2026-11-24 22:50:00+05
270	79	requested	cancelled	7	2026-11-25 04:01:21.341+05
271	80	\N	requested	16	2026-11-24 23:49:00+05
272	80	requested	cancelled	16	2026-11-25 06:48:27.229+05
273	81	\N	requested	2	2026-11-25 00:16:00+05
274	81	requested	accepted	27	2026-11-25 01:20:05.255+05
275	81	accepted	started	27	2026-11-25 11:13:00+05
276	81	started	completed	27	2026-11-25 11:30:42.857+05
277	82	\N	requested	12	2026-11-25 01:54:00+05
278	82	requested	cancelled	\N	2026-11-25 10:35:00+05
279	83	\N	requested	1	2026-11-25 06:56:00+05
280	83	requested	accepted	33	2026-11-25 07:14:30.685+05
281	83	accepted	started	33	2026-11-25 07:46:00+05
282	83	started	completed	33	2026-11-25 08:58:17.142+05
283	84	\N	requested	1	2026-11-25 08:40:00+05
284	84	requested	accepted	35	2026-11-25 11:06:29.731+05
285	84	accepted	started	35	2026-11-25 18:40:00+05
286	84	started	completed	35	2026-11-25 19:49:12.857+05
287	85	\N	requested	2	2026-11-26 02:37:00+05
288	85	requested	accepted	34	2026-11-26 03:06:32.693+05
289	85	accepted	started	34	2026-11-26 08:32:00+05
290	85	started	completed	34	2026-11-26 09:03:00+05
291	86	\N	requested	18	2026-11-26 09:09:00+05
292	86	requested	accepted	31	2026-11-26 09:47:45.899+05
293	86	accepted	started	31	2026-11-26 11:34:00+05
294	86	started	completed	31	2026-11-26 12:01:47.142+05
295	87	\N	requested	17	2026-11-26 13:18:00+05
296	87	requested	accepted	26	2026-11-26 16:05:04.576+05
297	87	accepted	started	26	2026-11-26 19:51:00+05
298	87	started	completed	26	2026-11-26 20:47:55.714+05
299	88	\N	requested	16	2026-11-27 01:46:00+05
300	88	requested	accepted	35	2026-11-27 04:00:30.494+05
301	88	accepted	started	35	2026-11-27 09:08:00+05
302	88	started	completed	35	2026-11-27 10:13:38.571+05
303	89	\N	requested	2	2026-11-27 14:00:00+05
304	89	requested	cancelled	2	2026-11-27 15:23:05.066+05
305	90	\N	requested	1	2026-11-28 03:03:00+05
306	90	requested	cancelled	\N	2026-11-28 09:30:00+05
307	91	\N	requested	2	2026-11-28 18:24:00+05
308	91	requested	accepted	30	2026-11-28 18:35:44.18+05
309	91	accepted	started	30	2026-11-28 18:53:00+05
310	91	started	completed	30	2026-11-28 20:00:47.142+05
311	92	\N	requested	23	2026-11-28 19:52:00+05
312	92	requested	accepted	31	2026-11-29 00:43:05.535+05
313	92	accepted	started	31	2026-11-29 10:02:00+05
314	92	started	completed	31	2026-11-29 10:28:51.428+05
315	93	\N	requested	10	2026-11-29 08:06:00+05
316	93	requested	accepted	29	2026-11-29 08:30:52.801+05
317	93	accepted	started	29	2026-11-29 09:18:00+05
318	93	started	completed	29	2026-11-29 09:54:34.285+05
319	94	\N	requested	21	2026-11-29 12:23:00+05
320	94	requested	cancelled	21	2026-11-29 14:25:48.933+05
321	95	\N	requested	9	2026-11-29 17:40:00+05
322	95	requested	accepted	27	2026-11-29 18:21:50.132+05
323	95	accepted	started	27	2026-11-29 19:17:00+05
324	95	started	completed	27	2026-11-29 19:39:25.714+05
325	96	\N	requested	4	2026-11-29 18:31:00+05
326	96	requested	accepted	31	2026-11-29 19:10:00.588+05
327	96	accepted	started	31	2026-11-29 20:47:00+05
328	96	started	completed	31	2026-11-29 21:18:42.857+05
329	97	\N	requested	9	2026-11-29 23:46:00+05
330	97	requested	cancelled	9	2026-11-30 04:56:27.583+05
331	98	\N	requested	13	2026-11-30 01:18:00+05
332	98	requested	cancelled	\N	2026-11-30 08:00:00+05
333	99	\N	requested	2	2026-11-30 05:12:00+05
334	99	requested	accepted	35	2026-11-30 06:02:49.907+05
335	99	accepted	started	35	2026-11-30 10:54:00+05
336	99	started	completed	35	2026-11-30 12:02:51.428+05
337	100	\N	requested	24	2026-11-30 06:27:00+05
338	100	requested	cancelled	24	2026-11-30 13:15:43.423+05
339	101	\N	requested	2	2026-11-30 19:50:00+05
340	101	requested	accepted	26	2026-11-30 19:59:52.714+05
341	101	accepted	started	26	2026-11-30 21:54:00+05
342	101	started	completed	26	2026-11-30 22:06:21.428+05
343	102	\N	requested	6	2026-12-01 14:28:00+05
344	102	requested	cancelled	6	2026-12-01 17:37:19.448+05
345	103	\N	requested	10	2026-12-02 10:47:00+05
346	103	requested	accepted	34	2026-12-02 13:09:13.908+05
347	103	accepted	started	34	2026-12-02 17:54:00+05
348	103	started	completed	34	2026-12-02 18:28:08.571+05
349	104	\N	requested	11	2026-12-02 20:50:00+05
350	104	requested	accepted	35	2026-12-03 00:27:38.634+05
351	104	accepted	started	35	2026-12-03 08:46:00+05
352	104	started	completed	35	2026-12-03 09:02:25.714+05
353	105	\N	requested	1	2026-12-03 23:53:00+05
354	105	requested	accepted	29	2026-12-04 01:01:04.378+05
355	105	accepted	started	29	2026-12-04 08:07:00+05
356	105	started	completed	29	2026-12-04 08:17:47.142+05
357	106	\N	requested	11	2026-12-04 01:24:00+05
358	106	requested	accepted	28	2026-12-04 02:58:55.543+05
359	106	accepted	started	28	2026-12-04 07:50:00+05
360	106	started	completed	28	2026-12-04 09:00:30+05
361	107	\N	requested	5	2026-12-04 02:15:00+05
362	107	requested	accepted	32	2026-12-04 02:57:28.58+05
363	107	accepted	started	32	2026-12-04 11:16:00+05
364	107	started	completed	32	2026-12-04 11:50:21.428+05
365	108	\N	requested	16	2026-12-04 06:10:00+05
366	108	requested	cancelled	16	2026-12-04 07:58:20.648+05
367	109	\N	requested	19	2026-12-05 10:02:00+05
368	109	requested	accepted	32	2026-12-05 10:37:59.45+05
369	109	accepted	started	32	2026-12-05 20:38:00+05
370	109	started	completed	32	2026-12-05 21:36:38.571+05
371	110	\N	requested	14	2026-12-05 11:34:00+05
372	110	requested	cancelled	14	2026-12-05 15:02:19.15+05
373	111	\N	requested	1	2026-12-05 12:39:00+05
374	111	requested	accepted	27	2026-12-05 13:46:47.557+05
375	111	accepted	started	27	2026-12-05 16:53:00+05
376	111	started	completed	27	2026-12-05 17:11:08.571+05
377	112	\N	requested	2	2026-12-05 21:22:00+05
378	112	requested	accepted	32	2026-12-06 01:06:36.534+05
379	112	accepted	started	32	2026-12-06 08:42:00+05
380	112	started	completed	32	2026-12-06 09:10:34.285+05
381	113	\N	requested	20	2026-12-05 21:42:00+05
382	113	requested	accepted	33	2026-12-05 22:52:16.509+05
383	113	accepted	started	33	2026-12-06 08:23:00+05
384	113	started	completed	33	2026-12-06 09:27:51.428+05
385	114	\N	requested	22	2026-12-06 00:05:00+05
386	114	requested	accepted	27	2026-12-06 01:09:20.139+05
387	114	accepted	started	27	2026-12-06 07:20:00+05
388	114	started	completed	27	2026-12-06 07:46:55.714+05
389	115	\N	requested	1	2026-12-06 03:03:00+05
390	115	requested	accepted	26	2026-12-06 07:39:56.556+05
391	115	accepted	started	26	2026-12-06 17:25:00+05
392	115	started	completed	26	2026-12-06 18:12:25.714+05
393	116	\N	requested	1	2026-12-06 06:29:00+05
394	116	requested	cancelled	1	2026-12-06 07:17:37.954+05
395	117	\N	requested	1	2026-12-06 07:14:00+05
396	117	requested	accepted	33	2026-12-06 07:32:53.302+05
397	117	accepted	started	33	2026-12-06 10:24:00+05
398	117	started	completed	33	2026-12-06 11:38:47.142+05
399	118	\N	requested	24	2026-12-06 15:28:00+05
400	118	requested	cancelled	24	2026-12-06 17:56:31.198+05
401	119	\N	requested	2	2026-12-06 17:54:00+05
402	119	requested	cancelled	\N	2026-12-06 22:05:00+05
403	120	\N	requested	20	2026-12-07 03:41:00+05
404	120	requested	accepted	29	2026-12-07 05:31:39.63+05
405	120	accepted	started	29	2026-12-07 08:17:00+05
406	120	started	completed	29	2026-12-07 08:46:00+05
407	121	\N	requested	16	2026-12-07 06:52:00+05
408	121	requested	accepted	33	2026-12-07 07:27:34.735+05
409	121	accepted	started	33	2026-12-07 09:09:00+05
410	121	started	completed	33	2026-12-07 09:40:00+05
411	122	\N	requested	18	2026-12-07 07:54:00+05
412	122	requested	accepted	26	2026-12-07 09:28:33.112+05
413	122	accepted	started	26	2026-12-07 18:03:00+05
414	122	started	completed	26	2026-12-07 18:19:00+05
415	123	\N	requested	9	2026-12-08 00:36:00+05
416	123	requested	accepted	27	2026-12-08 01:33:07.635+05
417	123	accepted	started	27	2026-12-08 08:28:00+05
418	123	started	completed	27	2026-12-08 08:46:12.857+05
419	124	\N	requested	8	2026-12-08 01:35:00+05
420	124	requested	accepted	34	2026-12-08 02:52:02.929+05
421	124	accepted	started	34	2026-12-08 08:09:00+05
422	124	started	completed	34	2026-12-08 08:45:38.571+05
423	125	\N	requested	24	2026-12-08 02:17:00+05
424	125	requested	accepted	30	2026-12-08 03:46:37.478+05
425	125	accepted	started	30	2026-12-08 08:24:00+05
426	125	started	completed	30	2026-12-08 09:13:47.142+05
427	126	\N	requested	24	2026-12-08 14:31:00+05
428	126	requested	cancelled	\N	2026-12-08 20:45:00+05
429	127	\N	requested	19	2026-12-09 14:12:00+05
430	127	requested	accepted	27	2026-12-09 15:05:24.739+05
431	127	accepted	started	27	2026-12-09 16:59:00+05
432	127	started	completed	27	2026-12-09 17:21:21.428+05
433	128	\N	requested	7	2026-12-09 17:44:00+05
434	128	requested	cancelled	\N	2026-12-10 07:50:00+05
435	129	\N	requested	8	2026-12-09 20:19:00+05
436	129	requested	accepted	26	2026-12-09 20:43:00.192+05
437	129	accepted	started	26	2026-12-09 21:23:00+05
438	129	started	completed	26	2026-12-09 22:05:08.571+05
439	130	\N	requested	6	2026-12-09 22:23:00+05
440	130	requested	accepted	35	2026-12-09 23:11:44.225+05
441	130	accepted	started	35	2026-12-10 10:26:00+05
442	130	started	completed	35	2026-12-10 11:26:21.428+05
443	131	\N	requested	1	2026-12-10 02:28:00+05
444	131	requested	accepted	32	2026-12-10 02:48:26.367+05
445	131	accepted	started	32	2026-12-10 07:22:00+05
446	131	started	completed	32	2026-12-10 07:56:21.428+05
447	132	\N	requested	21	2026-12-10 04:04:00+05
448	132	requested	accepted	30	2026-12-10 06:42:41.78+05
449	132	accepted	started	30	2026-12-10 18:13:00+05
450	132	started	completed	30	2026-12-10 18:33:00+05
451	133	\N	requested	17	2026-12-10 11:29:00+05
452	133	requested	accepted	31	2026-12-10 13:14:21.082+05
453	133	accepted	started	31	2026-12-10 18:56:00+05
454	133	started	completed	31	2026-12-10 19:33:34.285+05
455	134	\N	requested	5	2026-12-10 12:53:00+05
456	134	requested	accepted	27	2026-12-10 13:21:38.738+05
457	134	accepted	started	27	2026-12-10 15:51:00+05
458	134	started	completed	27	2026-12-10 16:20:04.285+05
459	135	\N	requested	12	2026-12-10 14:22:00+05
460	135	requested	cancelled	12	2026-12-10 15:28:51.876+05
461	136	\N	requested	2	2026-12-11 05:15:00+05
462	136	requested	accepted	26	2026-12-11 07:38:10.848+05
463	136	accepted	started	26	2026-12-11 11:55:00+05
464	136	started	completed	26	2026-12-11 12:27:30+05
465	137	\N	requested	8	2026-12-12 00:43:00+05
466	137	requested	accepted	28	2026-12-12 03:31:46.829+05
467	137	accepted	started	28	2026-12-12 08:02:00+05
468	137	started	completed	28	2026-12-12 09:20:34.285+05
469	138	\N	requested	2	2026-12-12 01:00:00+05
470	138	requested	accepted	27	2026-12-12 04:57:23.971+05
471	138	accepted	started	27	2026-12-12 10:33:00+05
472	138	started	completed	27	2026-12-12 11:09:38.571+05
473	139	\N	requested	25	2026-12-12 03:27:00+05
474	139	requested	accepted	32	2026-12-12 05:59:19.366+05
475	139	accepted	started	32	2026-12-12 10:53:00+05
476	139	started	completed	32	2026-12-12 11:41:51.428+05
477	140	\N	requested	14	2026-12-12 04:30:00+05
478	140	requested	accepted	33	2026-12-12 04:43:03.41+05
479	140	accepted	started	33	2026-12-12 07:07:00+05
480	140	started	completed	33	2026-12-12 07:50:42.857+05
481	141	\N	requested	9	2026-12-12 19:06:00+05
482	141	requested	accepted	35	2026-12-12 22:55:40.181+05
483	141	accepted	started	35	2026-12-13 09:24:00+05
484	141	started	completed	35	2026-12-13 09:34:00+05
485	142	\N	requested	7	2026-12-12 23:54:00+05
486	142	requested	accepted	28	2026-12-13 02:58:20.488+05
487	142	accepted	started	28	2026-12-13 10:03:00+05
488	142	started	completed	28	2026-12-13 10:57:21.428+05
489	143	\N	requested	14	2026-12-13 00:37:00+05
490	143	requested	accepted	26	2026-12-13 01:30:48.568+05
491	143	accepted	started	26	2026-12-13 11:43:00+05
492	143	started	completed	26	2026-12-13 12:24:21.428+05
493	144	\N	requested	2	2026-12-13 05:08:00+05
494	144	requested	accepted	26	2026-12-13 09:06:14.662+05
495	144	accepted	started	26	2026-12-13 15:27:00+05
496	144	started	completed	26	2026-12-13 15:50:47.142+05
497	145	\N	requested	13	2026-12-13 06:12:00+05
498	145	requested	accepted	30	2026-12-13 07:03:35.071+05
499	145	accepted	started	30	2026-12-13 09:31:00+05
500	145	started	completed	30	2026-12-13 09:59:38.571+05
501	146	\N	requested	5	2026-12-13 10:16:00+05
502	146	requested	accepted	27	2026-12-13 10:22:58.467+05
503	146	accepted	started	27	2026-12-13 11:05:00+05
504	146	started	completed	27	2026-12-13 11:27:04.285+05
505	147	\N	requested	2	2026-12-13 19:56:00+05
506	147	requested	accepted	30	2026-12-14 00:21:01.854+05
507	147	accepted	started	30	2026-12-14 08:29:00+05
508	147	started	completed	30	2026-12-14 08:35:25.714+05
509	148	\N	requested	6	2026-12-14 00:35:00+05
510	148	requested	accepted	29	2026-12-14 02:12:42.908+05
511	148	accepted	started	29	2026-12-14 09:58:00+05
512	148	started	completed	29	2026-12-14 10:18:38.571+05
513	149	\N	requested	15	2026-12-14 18:22:00+05
514	149	requested	cancelled	\N	2026-12-15 09:20:00+05
515	150	\N	requested	20	2026-12-15 08:21:00+05
516	150	requested	accepted	29	2026-12-15 10:49:39.576+05
517	150	accepted	started	29	2026-12-15 18:24:00+05
518	150	started	completed	29	2026-12-15 19:25:38.571+05
519	151	\N	requested	5	2026-12-15 12:37:00+05
520	151	requested	accepted	26	2026-12-15 13:30:40.234+05
521	151	accepted	started	26	2026-12-15 16:36:00+05
522	151	started	completed	26	2026-12-15 17:17:21.428+05
523	152	\N	requested	2	2026-12-15 22:06:00+05
524	152	requested	accepted	32	2026-12-16 01:12:13.736+05
525	152	accepted	started	32	2026-12-16 11:27:00+05
526	152	started	completed	32	2026-12-16 11:55:00+05
527	153	\N	requested	15	2026-12-16 01:07:00+05
528	153	requested	accepted	30	2026-12-16 01:54:15.996+05
529	153	accepted	started	30	2026-12-16 11:42:00+05
530	153	started	completed	30	2026-12-16 12:39:30+05
531	154	\N	requested	7	2026-12-16 08:12:00+05
532	154	requested	accepted	32	2026-12-16 13:00:19.221+05
533	154	accepted	started	32	2026-12-16 21:57:00+05
534	154	started	completed	32	2026-12-16 22:37:55.714+05
535	155	\N	requested	23	2026-12-16 09:17:00+05
536	155	requested	accepted	26	2026-12-16 09:41:45.743+05
537	155	accepted	started	26	2026-12-16 15:34:00+05
538	155	started	completed	26	2026-12-16 16:02:00+05
539	156	\N	requested	16	2026-12-16 09:54:00+05
540	156	requested	accepted	32	2026-12-16 11:33:42.052+05
541	156	accepted	started	32	2026-12-16 15:23:00+05
542	156	started	completed	32	2026-12-16 15:30:12.857+05
543	157	\N	requested	6	2026-12-16 20:27:00+05
544	157	requested	accepted	28	2026-12-17 00:24:37.03+05
545	157	accepted	started	28	2026-12-17 08:07:00+05
546	157	started	completed	28	2026-12-17 08:26:12.857+05
547	158	\N	requested	11	2026-12-17 23:02:00+05
548	158	requested	accepted	34	2026-12-18 00:31:04.776+05
549	158	accepted	started	34	2026-12-18 10:34:00+05
550	158	started	completed	34	2026-12-18 11:10:34.285+05
551	159	\N	requested	5	2026-12-18 06:06:00+05
552	159	requested	cancelled	5	2026-12-18 06:30:00.234+05
553	160	\N	requested	6	2026-12-18 08:33:00+05
554	160	requested	accepted	28	2026-12-18 09:03:59.891+05
555	160	accepted	started	28	2026-12-18 09:48:00+05
556	160	started	completed	28	2026-12-18 10:28:00+05
557	161	\N	requested	24	2026-12-18 12:34:00+05
558	161	requested	accepted	26	2026-12-18 12:52:23.212+05
559	161	accepted	started	26	2026-12-18 15:07:00+05
560	161	started	completed	26	2026-12-18 15:38:55.714+05
561	162	\N	requested	18	2026-12-19 04:26:00+05
562	162	requested	cancelled	18	2026-12-19 07:34:05.088+05
563	163	\N	requested	1	2026-12-19 06:15:00+05
564	163	requested	accepted	33	2026-12-19 08:00:02.388+05
565	163	accepted	started	33	2026-12-19 15:23:00+05
566	163	started	completed	33	2026-12-19 15:49:34.285+05
567	164	\N	requested	23	2026-12-20 00:56:00+05
568	164	requested	accepted	31	2026-12-20 02:11:19.452+05
569	164	accepted	started	31	2026-12-20 07:22:00+05
570	164	started	completed	31	2026-12-20 07:53:51.428+05
571	165	\N	requested	2	2026-12-20 04:18:00+05
572	165	requested	cancelled	2	2026-12-20 10:28:27.273+05
573	166	\N	requested	21	2026-12-20 04:59:00+05
574	166	requested	accepted	28	2026-12-20 06:28:21.7+05
575	166	accepted	started	28	2026-12-20 12:02:00+05
576	166	started	completed	28	2026-12-20 12:16:12.857+05
577	167	\N	requested	1	2026-12-20 07:27:00+05
578	167	requested	accepted	35	2026-12-20 10:56:19.82+05
579	167	accepted	started	35	2026-12-20 21:23:00+05
580	167	started	completed	35	2026-12-20 22:11:00+05
581	168	\N	requested	9	2026-12-20 20:42:00+05
582	168	requested	accepted	33	2026-12-21 01:13:42.283+05
583	168	accepted	started	33	2026-12-21 11:08:00+05
584	168	started	completed	33	2026-12-21 11:44:17.142+05
585	169	\N	requested	16	2026-12-21 00:39:00+05
586	169	requested	accepted	34	2026-12-21 04:41:21.31+05
587	169	accepted	started	34	2026-12-21 10:03:00+05
588	169	started	completed	34	2026-12-21 10:26:55.714+05
589	170	\N	requested	18	2026-12-21 10:30:00+05
590	170	requested	accepted	26	2026-12-21 11:41:28.339+05
591	170	accepted	started	26	2026-12-21 16:47:00+05
592	170	started	completed	26	2026-12-21 17:26:08.571+05
593	171	\N	requested	2	2026-12-22 01:17:00+05
594	171	requested	accepted	31	2026-12-22 02:29:53.725+05
595	171	accepted	started	31	2026-12-22 08:32:00+05
596	171	started	completed	31	2026-12-22 08:45:30+05
597	172	\N	requested	15	2026-12-22 04:03:00+05
598	172	requested	accepted	26	2026-12-22 06:57:46.897+05
599	172	accepted	started	26	2026-12-22 17:22:00+05
600	172	started	completed	26	2026-12-22 18:00:51.428+05
601	173	\N	requested	8	2026-12-22 04:27:00+05
602	173	requested	accepted	26	2026-12-22 05:19:23.236+05
603	173	accepted	started	26	2026-12-22 10:05:00+05
604	173	started	completed	26	2026-12-22 11:58:17.142+05
605	174	\N	requested	2	2026-12-22 10:02:00+05
606	174	requested	cancelled	2	2026-12-22 10:44:21.416+05
607	175	\N	requested	16	2026-12-23 01:43:00+05
608	175	requested	accepted	32	2026-12-23 03:48:56.392+05
609	175	accepted	started	32	2026-12-23 08:22:00+05
610	175	started	completed	32	2026-12-23 08:53:38.571+05
611	176	\N	requested	1	2026-12-23 08:56:00+05
612	176	requested	accepted	29	2026-12-23 10:05:12.181+05
613	176	accepted	started	29	2026-12-23 16:27:00+05
614	176	started	completed	29	2026-12-23 17:11:38.571+05
615	177	\N	requested	18	2026-12-23 15:32:00+05
616	177	requested	cancelled	\N	2026-12-23 21:45:00+05
617	178	\N	requested	1	2026-12-23 18:24:00+05
618	178	requested	accepted	34	2026-12-23 18:50:37.505+05
619	178	accepted	started	34	2026-12-23 19:41:00+05
620	178	started	completed	34	2026-12-23 20:01:21.428+05
621	179	\N	requested	2	2026-12-23 22:06:00+05
622	179	requested	accepted	28	2026-12-24 00:56:50.403+05
623	179	accepted	started	28	2026-12-24 07:58:00+05
624	179	started	completed	28	2026-12-24 09:27:04.285+05
625	180	\N	requested	3	2026-12-23 22:21:00+05
626	180	requested	accepted	27	2026-12-24 01:48:44.27+05
627	180	accepted	started	27	2026-12-24 07:18:00+05
628	180	started	completed	27	2026-12-24 07:50:25.714+05
629	181	\N	requested	2	2026-12-24 06:52:00+05
630	181	requested	cancelled	2	2026-12-24 11:58:33.936+05
631	182	\N	requested	16	2026-12-24 19:57:00+05
632	182	requested	accepted	33	2026-12-24 23:04:23.764+05
633	182	accepted	started	33	2026-12-25 10:57:00+05
634	182	started	completed	33	2026-12-25 11:53:51.428+05
635	183	\N	requested	2	2026-12-24 21:22:00+05
636	183	requested	accepted	29	2026-12-25 02:37:29.802+05
637	183	accepted	started	29	2026-12-25 09:21:00+05
638	183	started	completed	29	2026-12-25 09:53:08.571+05
639	184	\N	requested	9	2026-12-25 10:54:00+05
640	184	requested	accepted	29	2026-12-25 14:06:56.874+05
641	184	accepted	started	29	2026-12-25 19:57:00+05
642	184	started	completed	29	2026-12-25 21:01:51.428+05
643	185	\N	requested	1	2026-12-25 16:53:00+05
644	185	requested	accepted	30	2026-12-25 17:39:54.743+05
645	185	accepted	started	30	2026-12-25 19:51:00+05
646	185	started	completed	30	2026-12-25 20:49:38.571+05
647	186	\N	requested	2	2026-12-26 02:02:00+05
648	186	requested	cancelled	\N	2026-12-26 08:20:00+05
649	187	\N	requested	5	2026-12-26 08:02:00+05
650	187	requested	cancelled	5	2026-12-26 08:38:54.379+05
651	188	\N	requested	1	2026-12-26 16:28:00+05
652	188	requested	cancelled	1	2026-12-26 18:48:39.329+05
653	189	\N	requested	10	2026-12-26 19:39:00+05
654	189	requested	accepted	33	2026-12-27 00:23:39.272+05
655	189	accepted	started	33	2026-12-27 08:42:00+05
656	189	started	completed	33	2026-12-27 09:10:42.857+05
657	190	\N	requested	1	2026-12-26 20:21:00+05
658	190	requested	accepted	28	2026-12-26 23:19:25.017+05
659	190	accepted	started	28	2026-12-27 08:22:00+05
660	190	started	completed	28	2026-12-27 09:34:30+05
661	191	\N	requested	20	2026-12-27 04:29:00+05
662	191	requested	accepted	30	2026-12-27 08:39:24.163+05
663	191	accepted	started	30	2026-12-27 17:26:00+05
664	191	started	completed	30	2026-12-27 18:17:21.428+05
665	192	\N	requested	19	2026-12-27 04:32:00+05
666	192	requested	accepted	35	2026-12-27 04:55:02.089+05
667	192	accepted	started	35	2026-12-27 08:30:00+05
668	192	started	completed	35	2026-12-27 08:40:00+05
669	193	\N	requested	23	2026-12-27 14:55:00+05
670	193	requested	accepted	28	2026-12-27 16:53:14.333+05
671	193	accepted	started	28	2026-12-27 20:57:00+05
672	193	started	completed	28	2026-12-27 22:27:47.142+05
673	194	\N	requested	9	2026-12-28 17:28:00+05
674	194	requested	accepted	32	2026-12-28 17:52:35.745+05
675	194	accepted	started	32	2026-12-28 20:32:00+05
676	194	started	completed	32	2026-12-28 20:54:47.142+05
677	195	\N	requested	18	2026-12-28 19:48:00+05
678	195	requested	accepted	32	2026-12-28 21:25:18.862+05
679	195	accepted	started	32	2026-12-29 08:07:00+05
680	195	started	completed	32	2026-12-29 08:54:08.571+05
681	196	\N	requested	24	2026-12-29 05:59:00+05
682	196	requested	accepted	29	2026-12-29 06:50:22.227+05
683	196	accepted	started	29	2026-12-29 15:29:00+05
684	196	started	completed	29	2026-12-29 15:48:30+05
685	197	\N	requested	11	2026-12-29 09:56:00+05
686	197	requested	accepted	34	2026-12-29 13:25:59.396+05
687	197	accepted	started	34	2026-12-29 17:54:00+05
688	197	started	completed	34	2026-12-29 18:22:21.428+05
689	198	\N	requested	1	2026-12-29 11:56:00+05
690	198	requested	accepted	28	2026-12-29 13:56:28.37+05
691	198	accepted	started	28	2026-12-29 16:56:00+05
692	198	started	completed	28	2026-12-29 17:32:42.857+05
693	199	\N	requested	3	2026-12-30 08:43:00+05
694	199	requested	accepted	26	2026-12-30 12:18:19.128+05
695	199	accepted	started	26	2026-12-30 18:01:00+05
696	199	started	completed	26	2026-12-30 18:37:17.142+05
697	200	\N	requested	16	2026-12-30 11:39:00+05
698	200	requested	accepted	29	2026-12-30 14:12:28.938+05
699	200	accepted	started	29	2026-12-30 18:15:00+05
700	200	started	completed	29	2026-12-30 18:31:00+05
701	201	\N	requested	16	2026-12-31 01:42:52.203+05
702	202	\N	requested	10	2026-12-31 01:44:52.203+05
703	203	\N	requested	19	2026-12-31 01:47:52.203+05
704	204	\N	requested	1	2026-12-31 01:49:52.203+05
705	204	requested	accepted	26	2026-12-31 02:03:00.861+05
706	205	\N	requested	5	2026-12-31 01:59:52.203+05
707	206	\N	requested	8	2026-12-31 02:02:52.203+05
708	207	\N	requested	13	2026-12-31 02:18:52.203+05
709	208	\N	requested	2	2026-12-31 02:24:52.203+05
710	208	requested	accepted	27	2026-12-31 02:27:14.236+05
\.


--
-- Data for Name: rides; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.rides (id, rider_id, driver_id, vehicle_id, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type, distance_km, estimated_fare, final_fare, commission, cancel_fee, status, booked_by, request_key, cancel_reason, created_at, updated_at) FROM stdin;
1	2	35	10	5	26	2026-11-01 07:50:00+05	1	car	20.6	1180	1180	118	0	completed	ai	demo-1793478540000-1793501400000	\N	2026-11-01 01:29:00+05	2026-11-01 08:45:08.571+05
2	15	\N	\N	26	73	2026-11-01 18:10:00+05	1	bike	14.8	386	\N	\N	0	cancelled	form	demo-1793487360000-1793538600000	rider	2026-11-01 03:56:00+05	2026-11-01 10:09:58.119+05
3	15	31	6	13	78	2026-11-01 09:35:00+05	1	bike	10.8	298	298	30	0	completed	ai	demo-1793497320000-1793507700000	\N	2026-11-01 06:42:00+05	2026-11-01 10:11:08.571+05
4	9	29	4	51	12	2026-11-01 17:45:00+05	3	car	12.6	780	780	78	0	completed	form	demo-1793527980000-1793537100000	\N	2026-11-01 15:13:00+05	2026-11-01 18:21:00+05
5	2	\N	\N	63	28	2026-11-02 07:25:00+05	1	bike	5.8	188	\N	\N	0	cancelled	form	demo-1793578800000-1793586300000	no_driver	2026-11-02 05:20:00+05	2026-11-02 07:40:00+05
6	2	34	9	13	2	2026-11-03 10:55:00+05	1	bike	9.8	276	276	28	0	completed	form	demo-1793642640000-1793685300000	\N	2026-11-02 23:04:00+05	2026-11-03 11:30:00+05
7	15	35	10	23	73	2026-11-03 15:05:00+05	2	car	17.0	1000	1000	100	0	completed	form	demo-1793647740000-1793700300000	\N	2026-11-03 00:29:00+05	2026-11-03 15:48:25.714+05
8	7	30	5	5	26	2026-11-03 10:15:00+05	2	car	20.6	1180	1180	118	0	completed	form	demo-1793663100000-1793682900000	\N	2026-11-03 04:45:00+05	2026-11-03 11:04:08.571+05
9	6	28	3	73	57	2026-11-04 07:05:00+05	1	car	10.4	670	670	67	0	completed	form	demo-1793719020000-1793757900000	\N	2026-11-03 20:17:00+05	2026-11-04 07:43:17.142+05
10	10	\N	\N	4	57	2026-11-04 11:40:00+05	1	bike	9.8	276	\N	\N	0	cancelled	form	demo-1793756880000-1793774400000	no_driver	2026-11-04 06:48:00+05	2026-11-04 11:55:00+05
11	12	30	5	30	5	2026-11-05 17:55:00+05	1	car	6.6	480	480	48	0	completed	form	demo-1793829660000-1793883300000	\N	2026-11-05 03:01:00+05	2026-11-05 18:18:08.571+05
12	1	\N	\N	4	51	2026-11-05 08:25:00+05	1	bike	11.1	305	\N	\N	0	cancelled	form	demo-1793831400000-1793849100000	rider	2026-11-05 03:30:00+05	2026-11-05 05:36:19.662+05
13	4	32	7	30	5	2026-11-05 21:05:00+05	1	car	6.6	480	480	48	0	completed	form	demo-1793848560000-1793894700000	\N	2026-11-05 08:16:00+05	2026-11-05 21:37:08.571+05
14	12	30	5	12	27	2026-11-06 07:00:00+05	1	car	5.4	420	420	42	0	completed	form	demo-1793878680000-1793930400000	\N	2026-11-05 16:38:00+05	2026-11-06 07:25:34.285+05
15	22	35	10	70	35	2026-11-06 07:45:00+05	1	car	24.5	1375	1375	138	0	completed	form	demo-1793908140000-1793933100000	\N	2026-11-06 00:49:00+05	2026-11-06 08:46:30+05
16	2	32	7	40	67	2026-11-06 15:15:00+05	1	car	12.5	775	775	78	0	completed	ai	demo-1793908440000-1793960100000	\N	2026-11-06 00:54:00+05	2026-11-06 15:48:47.142+05
17	2	\N	\N	14	40	2026-11-06 11:35:00+05	1	car	29.7	1635	\N	\N	0	cancelled	ai	demo-1793914380000-1793946900000	rider	2026-11-06 02:33:00+05	2026-11-06 09:44:34.992+05
18	18	31	6	31	14	2026-11-06 18:35:00+05	1	bike	11.9	322	322	33	0	completed	ai	demo-1793946480000-1793972100000	\N	2026-11-06 11:28:00+05	2026-11-06 19:00:30+05
19	2	28	3	40	22	2026-11-06 18:15:00+05	2	car	46.3	2465	2465	247	0	completed	ai	demo-1793950020000-1793970900000	\N	2026-11-06 12:27:00+05	2026-11-06 20:05:12.857+05
20	1	28	3	69	1	2026-11-07 10:50:00+05	2	car	30.9	1695	1695	170	0	completed	form	demo-1793980800000-1794030600000	\N	2026-11-06 21:00:00+05	2026-11-07 12:01:12.857+05
21	10	30	5	23	73	2026-11-07 15:25:00+05	3	car	17.0	1000	1000	100	0	completed	form	demo-1793996700000-1794047100000	\N	2026-11-07 01:25:00+05	2026-11-07 16:11:25.714+05
22	21	29	4	67	1	2026-11-07 09:20:00+05	2	car	20.7	1185	1185	119	0	completed	form	demo-1794013140000-1794025200000	\N	2026-11-07 05:59:00+05	2026-11-07 10:09:21.428+05
23	25	33	8	70	48	2026-11-09 10:45:00+05	2	car	25.1	1405	1405	141	0	completed	form	demo-1794176220000-1794203100000	\N	2026-11-09 03:17:00+05	2026-11-09 11:41:47.142+05
24	2	\N	\N	73	48	2026-11-09 09:50:00+05	1	car	19.8	1140	\N	\N	0	cancelled	form	demo-1794185940000-1794199800000	no_driver	2026-11-09 05:59:00+05	2026-11-09 10:05:00+05
25	24	30	5	13	56	2026-11-09 11:45:00+05	1	car	26.9	1495	1495	150	0	completed	ai	demo-1794192720000-1794206700000	\N	2026-11-09 07:52:00+05	2026-11-09 12:42:38.571+05
26	1	26	1	18	56	2026-11-10 10:40:00+05	1	car	34.4	1870	1870	187	0	completed	ai	demo-1794237360000-1794289200000	\N	2026-11-09 20:16:00+05	2026-11-10 12:05:42.857+05
27	15	34	9	12	78	2026-11-10 10:25:00+05	1	bike	11.0	302	302	31	0	completed	form	demo-1794237780000-1794288300000	\N	2026-11-09 20:23:00+05	2026-11-10 10:56:34.285+05
28	22	35	10	70	35	2026-11-10 09:15:00+05	1	car	24.5	1375	1375	138	0	completed	form	demo-1794243660000-1794284100000	\N	2026-11-09 22:01:00+05	2026-11-10 10:15:30+05
29	1	27	2	26	18	2026-11-10 17:05:00+05	1	bike	10.0	280	280	28	0	completed	form	demo-1794267000000-1794312300000	\N	2026-11-10 04:30:00+05	2026-11-10 17:44:25.714+05
30	15	\N	\N	28	65	2026-11-10 16:35:00+05	3	car	17.8	1040	\N	\N	0	cancelled	ai	demo-1794268380000-1794310500000	rider	2026-11-10 04:53:00+05	2026-11-10 11:22:24.442+05
31	7	33	8	69	32	2026-11-10 08:15:00+05	1	car	25.5	1425	1425	143	0	completed	form	demo-1794270600000-1794280500000	\N	2026-11-10 05:30:00+05	2026-11-10 09:20:38.571+05
32	19	30	5	69	2	2026-11-10 11:45:00+05	1	car	30.5	1675	1675	168	0	completed	ai	demo-1794286560000-1794293100000	\N	2026-11-10 09:56:00+05	2026-11-10 13:02:21.428+05
33	22	32	7	23	14	2026-11-10 21:25:00+05	1	car	15.0	900	900	90	0	completed	form	demo-1794325800000-1794327900000	\N	2026-11-10 20:50:00+05	2026-11-10 22:09:08.571+05
34	10	\N	\N	5	28	2026-11-11 11:00:00+05	1	car	20.1	1155	\N	\N	0	cancelled	ai	demo-1794370380000-1794376800000	rider	2026-11-11 09:13:00+05	2026-11-11 09:54:43.162+05
35	21	\N	\N	56	4	2026-11-11 18:10:00+05	1	car	30.7	1685	\N	\N	0	cancelled	ai	demo-1794397980000-1794402600000	rider	2026-11-11 16:53:00+05	2026-11-11 17:53:09.53+05
36	3	33	8	5	56	2026-11-12 11:40:00+05	2	car	27.5	1525	1525	153	0	completed	form	demo-1794432720000-1794465600000	\N	2026-11-12 02:32:00+05	2026-11-12 12:43:55.714+05
37	12	34	9	3	48	2026-11-12 11:30:00+05	1	bike	10.8	298	298	30	0	completed	ai	demo-1794457680000-1794465000000	\N	2026-11-12 09:28:00+05	2026-11-12 12:10:08.571+05
38	2	\N	\N	57	63	2026-11-12 20:10:00+05	1	car	16.5	975	\N	\N	0	cancelled	ai	demo-1794462060000-1794496200000	rider	2026-11-12 10:41:00+05	2026-11-12 15:03:59.466+05
39	21	34	9	33	60	2026-11-12 21:05:00+05	1	bike	10.8	298	298	30	0	completed	form	demo-1794463740000-1794499500000	\N	2026-11-12 11:09:00+05	2026-11-12 21:39:08.571+05
40	13	32	7	3	78	2026-11-13 08:50:00+05	1	car	15.4	920	920	92	0	completed	form	demo-1794531960000-1794541800000	\N	2026-11-13 06:06:00+05	2026-11-13 09:28:00+05
41	1	\N	\N	28	5	2026-11-13 20:45:00+05	3	car	20.1	1155	\N	\N	0	cancelled	ai	demo-1794559500000-1794584700000	rider	2026-11-13 13:45:00+05	2026-11-13 17:56:38.256+05
42	2	\N	\N	75	57	2026-11-14 10:10:00+05	2	car	3.9	345	\N	\N	0	cancelled	ai	demo-1794581520000-1794633000000	no_driver	2026-11-13 19:52:00+05	2026-11-14 10:25:00+05
43	16	31	6	2	18	2026-11-14 21:10:00+05	1	bike	7.7	230	230	23	0	completed	ai	demo-1794658680000-1794672600000	\N	2026-11-14 17:18:00+05	2026-11-14 21:28:30+05
44	3	35	10	73	23	2026-11-15 09:50:00+05	2	car	17.0	1000	1000	100	0	completed	ai	demo-1794689460000-1794718200000	\N	2026-11-15 01:51:00+05	2026-11-15 10:30:25.714+05
45	23	\N	\N	31	4	2026-11-15 19:45:00+05	1	bike	3.1	129	\N	\N	0	cancelled	ai	demo-1794706620000-1794753900000	no_driver	2026-11-15 06:37:00+05	2026-11-15 20:00:00+05
46	25	33	8	70	23	2026-11-15 07:50:00+05	1	car	25.5	1425	1425	143	0	completed	form	demo-1794707640000-1794711000000	\N	2026-11-15 06:54:00+05	2026-11-15 08:54:38.571+05
47	17	26	1	23	14	2026-11-15 18:50:00+05	1	car	15.0	900	900	90	0	completed	form	demo-1794741780000-1794750600000	\N	2026-11-15 16:23:00+05	2026-11-15 19:34:08.571+05
48	23	30	5	6	78	2026-11-16 10:55:00+05	3	car	15.7	935	935	94	0	completed	ai	demo-1794765540000-1794808500000	\N	2026-11-15 22:59:00+05	2026-11-16 11:37:38.571+05
49	18	29	4	35	22	2026-11-16 21:15:00+05	1	car	27.0	1500	1500	150	0	completed	ai	demo-1794794220000-1794845700000	\N	2026-11-16 06:57:00+05	2026-11-16 22:17:51.428+05
50	18	26	1	65	23	2026-11-16 11:45:00+05	1	car	16.2	960	960	96	0	completed	form	demo-1794799440000-1794811500000	\N	2026-11-16 08:24:00+05	2026-11-16 12:19:42.857+05
51	7	\N	\N	31	22	2026-11-16 20:20:00+05	1	car	24.0	1350	\N	\N	0	cancelled	ai	demo-1794826620000-1794842400000	rider	2026-11-16 15:57:00+05	2026-11-16 18:39:15.901+05
52	9	32	7	70	1	2026-11-17 08:55:00+05	1	car	27.5	1525	1525	153	0	completed	form	demo-1794841620000-1794887700000	\N	2026-11-16 20:07:00+05	2026-11-17 10:04:55.714+05
53	19	28	3	41	75	2026-11-17 20:30:00+05	2	car	14.0	850	850	85	0	completed	form	demo-1794876300000-1794929400000	\N	2026-11-17 05:45:00+05	2026-11-17 21:05:00+05
54	1	30	5	73	2	2026-11-17 08:15:00+05	1	car	17.8	1040	1040	104	0	completed	form	demo-1794880980000-1794885300000	\N	2026-11-17 07:03:00+05	2026-11-17 09:07:08.571+05
55	1	\N	\N	51	13	2026-11-17 16:35:00+05	1	bike	14.8	386	\N	\N	0	cancelled	form	demo-1794894900000-1794915300000	rider	2026-11-17 10:55:00+05	2026-11-17 13:41:45.214+05
56	1	33	8	14	1	2026-11-18 10:05:00+05	3	car	17.8	1040	1040	104	0	completed	form	demo-1794946260000-1794978300000	\N	2026-11-18 01:11:00+05	2026-11-18 10:51:08.571+05
57	2	29	4	18	48	2026-11-19 09:15:00+05	1	car	9.6	630	630	63	0	completed	form	demo-1795017540000-1795061700000	\N	2026-11-18 20:59:00+05	2026-11-19 09:48:34.285+05
58	13	29	4	75	38	2026-11-19 11:40:00+05	3	car	10.5	675	675	68	0	completed	form	demo-1795027980000-1795070400000	\N	2026-11-18 23:53:00+05	2026-11-19 12:04:30+05
59	9	32	7	33	5	2026-11-19 15:20:00+05	1	car	7.9	545	545	55	0	completed	form	demo-1795041660000-1795083600000	\N	2026-11-19 03:41:00+05	2026-11-19 15:40:55.714+05
60	2	\N	\N	68	35	2026-11-19 11:30:00+05	1	car	22.0	1250	\N	\N	0	cancelled	form	demo-1795049640000-1795069800000	rider	2026-11-19 05:54:00+05	2026-11-19 09:09:39.728+05
61	1	29	4	3	26	2026-11-20 09:00:00+05	2	car	16.5	975	975	98	0	completed	ai	demo-1795120020000-1795147200000	\N	2026-11-20 01:27:00+05	2026-11-20 09:39:21.428+05
62	1	\N	\N	23	75	2026-11-20 15:20:00+05	1	bike	10.9	300	\N	\N	0	cancelled	form	demo-1795132320000-1795170000000	rider	2026-11-20 04:52:00+05	2026-11-20 12:57:04.59+05
63	14	\N	\N	3	48	2026-11-20 09:00:00+05	1	bike	10.8	298	\N	\N	0	cancelled	ai	demo-1795135620000-1795147200000	rider	2026-11-20 05:47:00+05	2026-11-20 06:35:10.64+05
64	2	27	2	26	75	2026-11-20 21:15:00+05	1	bike	10.3	287	287	29	0	completed	form	demo-1795152960000-1795191300000	\N	2026-11-20 10:36:00+05	2026-11-20 21:44:04.285+05
65	18	\N	\N	5	56	2026-11-21 10:20:00+05	2	car	27.5	1525	\N	\N	0	cancelled	form	demo-1795198740000-1795238400000	rider	2026-11-20 23:19:00+05	2026-11-21 03:18:04.623+05
66	2	27	2	75	31	2026-11-21 09:10:00+05	1	bike	12.3	331	331	34	0	completed	form	demo-1795200300000-1795234200000	\N	2026-11-20 23:45:00+05	2026-11-21 09:45:21.428+05
67	15	\N	\N	67	32	2026-11-21 07:10:00+05	2	car	19.5	1125	\N	\N	0	cancelled	form	demo-1795209840000-1795227000000	rider	2026-11-21 02:24:00+05	2026-11-21 04:25:17.635+05
68	1	35	10	5	78	2026-11-21 10:00:00+05	2	car	13.3	815	815	82	0	completed	form	demo-1795210260000-1795237200000	\N	2026-11-21 02:31:00+05	2026-11-21 10:35:30+05
69	20	30	5	6	56	2026-11-21 10:00:00+05	2	car	27.8	1540	1540	154	0	completed	ai	demo-1795235280000-1795237200000	\N	2026-11-21 09:28:00+05	2026-11-21 11:11:34.285+05
70	13	33	8	11	26	2026-11-22 11:00:00+05	1	car	15.8	940	940	94	0	completed	ai	demo-1795304700000-1795327200000	\N	2026-11-22 04:45:00+05	2026-11-22 11:40:51.428+05
71	22	\N	\N	35	13	2026-11-22 21:05:00+05	2	car	8.1	555	\N	\N	0	cancelled	form	demo-1795315560000-1795363500000	rider	2026-11-22 07:46:00+05	2026-11-22 11:21:43.962+05
72	3	34	9	12	27	2026-11-22 11:35:00+05	1	bike	5.4	179	179	18	0	completed	form	demo-1795317720000-1795329300000	\N	2026-11-22 08:22:00+05	2026-11-22 11:58:34.285+05
73	2	27	2	69	40	2026-11-23 07:00:00+05	1	bike	1.0	82	82	9	0	completed	form	demo-1795373400000-1795399200000	\N	2026-11-22 23:50:00+05	2026-11-23 07:03:08.571+05
74	23	\N	\N	70	35	2026-11-23 11:55:00+05	1	car	24.5	1375	\N	\N	0	cancelled	ai	demo-1795383360000-1795416900000	rider	2026-11-23 02:36:00+05	2026-11-23 07:43:40.285+05
75	1	26	1	13	31	2026-11-24 07:40:00+05	2	car	7.3	515	515	52	0	completed	form	demo-1795477320000-1795488000000	\N	2026-11-24 04:42:00+05	2026-11-24 08:06:38.571+05
76	7	30	5	73	2	2026-11-24 08:40:00+05	1	car	17.8	1040	1040	104	0	completed	ai	demo-1795477500000-1795491600000	\N	2026-11-24 04:45:00+05	2026-11-24 09:24:08.571+05
77	8	26	1	27	18	2026-11-24 17:40:00+05	1	car	10.5	675	675	68	0	completed	form	demo-1795488900000-1795524000000	\N	2026-11-24 07:55:00+05	2026-11-24 18:05:30+05
78	19	33	8	78	60	2026-11-24 19:00:00+05	2	car	14.2	860	860	86	0	completed	form	demo-1795505460000-1795528800000	\N	2026-11-24 12:31:00+05	2026-11-24 19:43:25.714+05
79	7	\N	\N	68	28	2026-11-25 09:10:00+05	1	car	25.2	1410	\N	\N	0	cancelled	form	demo-1795542600000-1795579800000	rider	2026-11-24 22:50:00+05	2026-11-25 04:01:21.341+05
80	16	\N	\N	14	38	2026-11-25 08:55:00+05	1	car	13.3	815	\N	\N	0	cancelled	ai	demo-1795546140000-1795578900000	rider	2026-11-24 23:49:00+05	2026-11-25 06:48:27.229+05
81	2	27	2	11	23	2026-11-25 11:05:00+05	1	bike	5.0	170	170	17	0	completed	ai	demo-1795547760000-1795586700000	\N	2026-11-25 00:16:00+05	2026-11-25 11:30:42.857+05
82	12	\N	\N	5	51	2026-11-25 10:20:00+05	2	car	14.4	870	\N	\N	0	cancelled	form	demo-1795553640000-1795584000000	no_driver	2026-11-25 01:54:00+05	2026-11-25 10:35:00+05
83	1	33	8	69	41	2026-11-25 07:40:00+05	2	car	32.8	1790	1790	179	0	completed	ai	demo-1795571760000-1795574400000	\N	2026-11-25 06:56:00+05	2026-11-25 08:58:17.142+05
84	1	35	10	57	22	2026-11-25 18:35:00+05	3	car	30.9	1695	1695	170	0	completed	ai	demo-1795578000000-1795613700000	\N	2026-11-25 08:40:00+05	2026-11-25 19:49:12.857+05
85	2	34	9	11	51	2026-11-26 08:35:00+05	1	bike	9.8	276	276	28	0	completed	form	demo-1795642620000-1795664100000	\N	2026-11-26 02:37:00+05	2026-11-26 09:03:00+05
86	18	31	6	18	78	2026-11-26 11:35:00+05	1	bike	9.7	274	274	28	0	completed	ai	demo-1795666140000-1795674900000	\N	2026-11-26 09:09:00+05	2026-11-26 12:01:47.142+05
87	17	26	1	40	18	2026-11-26 19:50:00+05	2	car	23.3	1315	1315	132	0	completed	ai	demo-1795681080000-1795704600000	\N	2026-11-26 13:18:00+05	2026-11-26 20:47:55.714+05
88	16	35	10	13	56	2026-11-27 09:00:00+05	1	car	26.9	1495	1495	150	0	completed	form	demo-1795725960000-1795752000000	\N	2026-11-27 01:46:00+05	2026-11-27 10:13:38.571+05
89	2	\N	\N	23	67	2026-11-27 16:30:00+05	2	car	19.7	1135	\N	\N	0	cancelled	ai	demo-1795770000000-1795779000000	rider	2026-11-27 14:00:00+05	2026-11-27 15:23:05.066+05
90	1	\N	\N	68	38	2026-11-28 09:15:00+05	3	car	22.8	1290	\N	\N	0	cancelled	ai	demo-1795816980000-1795839300000	no_driver	2026-11-28 03:03:00+05	2026-11-28 09:30:00+05
91	2	30	5	56	73	2026-11-28 18:55:00+05	2	car	27.9	1545	1545	155	0	completed	form	demo-1795872240000-1795874100000	\N	2026-11-28 18:24:00+05	2026-11-28 20:00:47.142+05
92	23	31	6	60	23	2026-11-29 10:00:00+05	1	bike	11.6	316	316	32	0	completed	form	demo-1795877520000-1795928400000	\N	2026-11-28 19:52:00+05	2026-11-29 10:28:51.428+05
93	10	29	4	75	30	2026-11-29 09:15:00+05	1	car	12.4	770	770	77	0	completed	form	demo-1795921560000-1795925700000	\N	2026-11-29 08:06:00+05	2026-11-29 09:54:34.285+05
94	21	\N	\N	27	3	2026-11-29 17:45:00+05	1	bike	11.2	307	\N	\N	0	cancelled	form	demo-1795936980000-1795956300000	rider	2026-11-29 12:23:00+05	2026-11-29 14:25:48.933+05
95	9	27	2	28	63	2026-11-29 19:20:00+05	1	bike	5.8	188	188	19	0	completed	ai	demo-1795956000000-1795962000000	\N	2026-11-29 17:40:00+05	2026-11-29 19:39:25.714+05
96	4	31	6	23	6	2026-11-29 20:45:00+05	1	bike	10.6	294	294	30	0	completed	ai	demo-1795959060000-1795967100000	\N	2026-11-29 18:31:00+05	2026-11-29 21:18:42.857+05
97	9	\N	\N	11	48	2026-11-30 07:40:00+05	3	car	12.3	765	\N	\N	0	cancelled	ai	demo-1795977960000-1796006400000	rider	2026-11-29 23:46:00+05	2026-11-30 04:56:27.583+05
98	13	\N	\N	22	26	2026-11-30 07:45:00+05	2	car	39.7	2135	\N	\N	0	cancelled	ai	demo-1795983480000-1796006700000	no_driver	2026-11-30 01:18:00+05	2026-11-30 08:00:00+05
99	2	35	10	22	23	2026-11-30 10:55:00+05	2	car	28.4	1570	1570	157	0	completed	ai	demo-1795997520000-1796018100000	\N	2026-11-30 05:12:00+05	2026-11-30 12:02:51.428+05
100	24	\N	\N	31	75	2026-11-30 17:15:00+05	2	car	12.3	765	\N	\N	0	cancelled	ai	demo-1796002020000-1796040900000	rider	2026-11-30 06:27:00+05	2026-11-30 13:15:43.423+05
101	2	26	1	57	75	2026-11-30 21:55:00+05	1	car	3.9	345	345	35	0	completed	ai	demo-1796050200000-1796057700000	\N	2026-11-30 19:50:00+05	2026-11-30 22:06:21.428+05
102	6	\N	\N	33	73	2026-12-01 21:05:00+05	1	car	10.4	670	\N	\N	0	cancelled	form	demo-1796117280000-1796141100000	rider	2026-12-01 14:28:00+05	2026-12-01 17:37:19.448+05
103	10	34	9	78	11	2026-12-02 17:50:00+05	1	bike	12.2	329	329	33	0	completed	ai	demo-1796190420000-1796215800000	\N	2026-12-02 10:47:00+05	2026-12-02 18:28:08.571+05
104	11	35	10	20	32	2026-12-03 08:45:00+05	1	car	3.0	300	300	30	0	completed	ai	demo-1796226600000-1796269500000	\N	2026-12-02 20:50:00+05	2026-12-03 09:02:25.714+05
105	1	29	4	3	38	2026-12-04 08:10:00+05	1	car	1.3	215	215	22	0	completed	form	demo-1796323980000-1796353800000	\N	2026-12-03 23:53:00+05	2026-12-04 08:17:47.142+05
106	11	28	3	63	40	2026-12-04 07:50:00+05	1	car	31.5	1725	1725	173	0	completed	form	demo-1796329440000-1796352600000	\N	2026-12-04 01:24:00+05	2026-12-04 09:00:30+05
107	5	32	7	75	31	2026-12-04 11:10:00+05	3	car	12.3	765	765	77	0	completed	form	demo-1796332500000-1796364600000	\N	2026-12-04 02:15:00+05	2026-12-04 11:50:21.428+05
108	16	\N	\N	4	27	2026-12-04 09:00:00+05	1	bike	7.8	232	\N	\N	0	cancelled	form	demo-1796346600000-1796356800000	rider	2026-12-04 06:10:00+05	2026-12-04 07:58:20.648+05
109	19	32	7	23	70	2026-12-05 20:35:00+05	1	car	25.5	1425	1425	143	0	completed	form	demo-1796446920000-1796484900000	\N	2026-12-05 10:02:00+05	2026-12-05 21:36:38.571+05
110	14	\N	\N	57	69	2026-12-05 19:15:00+05	3	car	21.6	1230	\N	\N	0	cancelled	form	demo-1796452440000-1796480100000	rider	2026-12-05 11:34:00+05	2026-12-05 15:02:19.15+05
111	1	27	2	33	3	2026-12-05 16:45:00+05	1	bike	6.6	206	206	21	0	completed	ai	demo-1796456340000-1796471100000	\N	2026-12-05 12:39:00+05	2026-12-05 17:11:08.571+05
112	2	32	7	18	48	2026-12-06 08:45:00+05	2	car	9.6	630	630	63	0	completed	form	demo-1796487720000-1796528700000	\N	2026-12-05 21:22:00+05	2026-12-06 09:10:34.285+05
113	20	33	8	13	40	2026-12-06 08:15:00+05	1	car	28.4	1570	1570	157	0	completed	form	demo-1796488920000-1796526900000	\N	2026-12-05 21:42:00+05	2026-12-06 09:27:51.428+05
114	22	27	2	11	1	2026-12-06 07:15:00+05	1	bike	7.9	234	234	24	0	completed	ai	demo-1796497500000-1796523300000	\N	2026-12-06 00:05:00+05	2026-12-06 07:46:55.714+05
115	1	26	1	26	4	2026-12-06 17:20:00+05	1	car	18.4	1070	1070	107	0	completed	form	demo-1796508180000-1796559600000	\N	2026-12-06 03:03:00+05	2026-12-06 18:12:25.714+05
116	1	\N	\N	6	36	2026-12-06 08:20:00+05	3	car	11.2	710	\N	\N	0	cancelled	form	demo-1796520540000-1796527200000	rider	2026-12-06 06:29:00+05	2026-12-06 07:17:37.954+05
117	1	33	8	4	56	2026-12-06 10:20:00+05	2	car	30.7	1685	1685	169	0	completed	ai	demo-1796523240000-1796534400000	\N	2026-12-06 07:14:00+05	2026-12-06 11:38:47.142+05
118	24	\N	\N	27	4	2026-12-06 20:10:00+05	3	car	7.8	540	\N	\N	0	cancelled	ai	demo-1796552880000-1796569800000	rider	2026-12-06 15:28:00+05	2026-12-06 17:56:31.198+05
119	2	\N	\N	26	63	2026-12-06 21:50:00+05	2	car	13.3	815	\N	\N	0	cancelled	ai	demo-1796561640000-1796575800000	no_driver	2026-12-06 17:54:00+05	2026-12-06 22:05:00+05
120	20	29	4	13	2	2026-12-07 08:10:00+05	2	car	9.8	640	640	64	0	completed	form	demo-1796596860000-1796613000000	\N	2026-12-07 03:41:00+05	2026-12-07 08:46:00+05
121	16	33	8	63	51	2026-12-07 09:05:00+05	2	car	11.2	710	710	71	0	completed	form	demo-1796608320000-1796616300000	\N	2026-12-07 06:52:00+05	2026-12-07 09:40:00+05
122	18	26	1	32	13	2026-12-07 18:05:00+05	3	car	2.8	290	290	29	0	completed	ai	demo-1796612040000-1796648700000	\N	2026-12-07 07:54:00+05	2026-12-07 18:19:00+05
123	9	27	2	75	32	2026-12-08 08:25:00+05	1	bike	7.1	217	217	22	0	completed	form	demo-1796672160000-1796700300000	\N	2026-12-08 00:36:00+05	2026-12-08 08:46:12.857+05
124	8	34	9	65	33	2026-12-08 08:05:00+05	1	bike	12.9	344	344	35	0	completed	ai	demo-1796675700000-1796699100000	\N	2026-12-08 01:35:00+05	2026-12-08 08:45:38.571+05
125	24	30	5	67	32	2026-12-08 08:20:00+05	1	car	19.5	1125	1125	113	0	completed	ai	demo-1796678220000-1796700000000	\N	2026-12-08 02:17:00+05	2026-12-08 09:13:47.142+05
126	24	\N	\N	32	70	2026-12-08 20:30:00+05	2	car	20.7	1185	\N	\N	0	cancelled	ai	demo-1796722260000-1796743800000	no_driver	2026-12-08 14:31:00+05	2026-12-08 20:45:00+05
127	19	27	2	27	11	2026-12-09 16:55:00+05	1	bike	8.1	239	239	24	0	completed	form	demo-1796807520000-1796817300000	\N	2026-12-09 14:12:00+05	2026-12-09 17:21:21.428+05
128	7	\N	\N	13	1	2026-12-10 07:35:00+05	1	bike	12.8	342	\N	\N	0	cancelled	form	demo-1796820240000-1796870100000	no_driver	2026-12-09 17:44:00+05	2026-12-10 07:50:00+05
129	8	26	1	23	14	2026-12-09 21:25:00+05	2	car	15.0	900	900	90	0	completed	form	demo-1796829540000-1796833500000	\N	2026-12-09 20:19:00+05	2026-12-09 22:05:08.571+05
130	6	35	10	68	41	2026-12-10 10:20:00+05	2	car	26.3	1465	1465	147	0	completed	ai	demo-1796836980000-1796880000000	\N	2026-12-09 22:23:00+05	2026-12-10 11:26:21.428+05
131	1	32	7	11	28	2026-12-10 07:25:00+05	1	car	15.1	905	905	91	0	completed	form	demo-1796851680000-1796869500000	\N	2026-12-10 02:28:00+05	2026-12-10 07:56:21.428+05
132	21	30	5	32	3	2026-12-10 18:10:00+05	1	car	8.4	570	570	57	0	completed	form	demo-1796857440000-1796908200000	\N	2026-12-10 04:04:00+05	2026-12-10 18:33:00+05
133	17	31	6	57	6	2026-12-10 18:50:00+05	1	bike	13.8	364	364	37	0	completed	form	demo-1796884140000-1796910600000	\N	2026-12-10 11:29:00+05	2026-12-10 19:33:34.285+05
134	5	27	2	57	3	2026-12-10 15:50:00+05	1	bike	8.9	256	256	26	0	completed	form	demo-1796889180000-1796899800000	\N	2026-12-10 12:53:00+05	2026-12-10 16:20:04.285+05
135	12	\N	\N	35	4	2026-12-10 16:05:00+05	2	car	4.9	395	\N	\N	0	cancelled	ai	demo-1796894520000-1796900700000	rider	2026-12-10 14:22:00+05	2026-12-10 15:28:51.876+05
136	2	26	1	5	78	2026-12-11 11:55:00+05	2	car	13.3	815	815	82	0	completed	ai	demo-1796948100000-1796972100000	\N	2026-12-11 05:15:00+05	2026-12-11 12:27:30+05
137	8	28	3	75	56	2026-12-12 08:05:00+05	3	car	32.0	1750	1750	175	0	completed	form	demo-1797018180000-1797044700000	\N	2026-12-12 00:43:00+05	2026-12-12 09:20:34.285+05
138	2	27	2	4	48	2026-12-12 10:35:00+05	1	bike	14.3	375	375	38	0	completed	form	demo-1797019200000-1797053700000	\N	2026-12-12 01:00:00+05	2026-12-12 11:09:38.571+05
139	25	32	7	20	28	2026-12-12 10:55:00+05	1	car	18.6	1080	1080	108	0	completed	form	demo-1797028020000-1797054900000	\N	2026-12-12 03:27:00+05	2026-12-12 11:41:51.428+05
140	14	33	8	73	30	2026-12-12 07:10:00+05	2	car	17.6	1030	1030	103	0	completed	ai	demo-1797031800000-1797041400000	\N	2026-12-12 04:30:00+05	2026-12-12 07:50:42.857+05
141	9	35	10	18	57	2026-12-13 09:20:00+05	1	car	1.4	220	220	22	0	completed	ai	demo-1797084360000-1797135600000	\N	2026-12-12 19:06:00+05	2026-12-13 09:34:00+05
142	7	28	3	70	32	2026-12-13 10:00:00+05	3	car	20.7	1185	1185	119	0	completed	ai	demo-1797101640000-1797138000000	\N	2026-12-12 23:54:00+05	2026-12-13 10:57:21.428+05
143	14	26	1	69	78	2026-12-13 11:35:00+05	2	car	17.9	1045	1045	105	0	completed	ai	demo-1797104220000-1797143700000	\N	2026-12-13 00:37:00+05	2026-12-13 12:24:21.428+05
144	2	26	1	38	13	2026-12-13 15:30:00+05	2	car	8.3	565	565	57	0	completed	form	demo-1797120480000-1797157800000	\N	2026-12-13 05:08:00+05	2026-12-13 15:50:47.142+05
145	13	30	5	6	41	2026-12-13 09:25:00+05	2	car	8.7	585	585	59	0	completed	ai	demo-1797124320000-1797135900000	\N	2026-12-13 06:12:00+05	2026-12-13 09:59:38.571+05
146	5	27	2	18	1	2026-12-13 11:05:00+05	1	bike	8.9	256	256	26	0	completed	ai	demo-1797138960000-1797141900000	\N	2026-12-13 10:16:00+05	2026-12-13 11:27:04.285+05
147	2	30	5	73	78	2026-12-14 08:30:00+05	2	car	1.6	230	230	23	0	completed	form	demo-1797173760000-1797219000000	\N	2026-12-13 19:56:00+05	2026-12-14 08:35:25.714+05
148	6	29	4	6	41	2026-12-14 09:50:00+05	1	car	8.7	585	585	59	0	completed	ai	demo-1797190500000-1797223800000	\N	2026-12-14 00:35:00+05	2026-12-14 10:18:38.571+05
149	15	\N	\N	60	28	2026-12-15 09:05:00+05	1	bike	11.8	320	\N	\N	0	cancelled	form	demo-1797254520000-1797307500000	no_driver	2026-12-14 18:22:00+05	2026-12-15 09:20:00+05
150	20	29	4	23	70	2026-12-15 18:25:00+05	3	car	25.5	1425	1425	143	0	completed	ai	demo-1797304860000-1797341100000	\N	2026-12-15 08:21:00+05	2026-12-15 19:25:38.571+05
151	5	26	1	26	3	2026-12-15 16:35:00+05	3	car	16.5	975	975	98	0	completed	form	demo-1797320220000-1797334500000	\N	2026-12-15 12:37:00+05	2026-12-15 17:17:21.428+05
152	2	32	7	20	23	2026-12-16 11:30:00+05	1	car	9.8	640	640	64	0	completed	form	demo-1797354360000-1797402600000	\N	2026-12-15 22:06:00+05	2026-12-16 11:55:00+05
153	15	30	5	70	35	2026-12-16 11:45:00+05	1	car	24.5	1375	1375	138	0	completed	ai	demo-1797365220000-1797403500000	\N	2026-12-16 01:07:00+05	2026-12-16 12:39:30+05
154	7	32	7	48	12	2026-12-16 21:50:00+05	1	car	14.9	895	895	90	0	completed	form	demo-1797390720000-1797439800000	\N	2026-12-16 08:12:00+05	2026-12-16 22:37:55.714+05
155	23	26	1	23	5	2026-12-16 15:30:00+05	1	car	9.8	640	640	64	0	completed	form	demo-1797394620000-1797417000000	\N	2026-12-16 09:17:00+05	2026-12-16 16:02:00+05
156	16	32	7	36	18	2026-12-16 15:20:00+05	2	car	1.5	225	225	23	0	completed	form	demo-1797396840000-1797416400000	\N	2026-12-16 09:54:00+05	2026-12-16 15:30:12.857+05
157	6	28	3	20	27	2026-12-17 08:05:00+05	1	car	5.7	435	435	44	0	completed	ai	demo-1797434820000-1797476700000	\N	2026-12-16 20:27:00+05	2026-12-17 08:26:12.857+05
158	11	34	9	75	30	2026-12-18 10:30:00+05	1	bike	12.4	333	333	34	0	completed	ai	demo-1797530520000-1797571800000	\N	2026-12-17 23:02:00+05	2026-12-18 11:10:34.285+05
159	5	\N	\N	14	35	2026-12-18 07:55:00+05	1	bike	13.1	349	\N	\N	0	cancelled	ai	demo-1797555960000-1797562500000	rider	2026-12-18 06:06:00+05	2026-12-18 06:30:00.234+05
160	6	28	3	63	35	2026-12-18 09:50:00+05	2	car	16.8	990	990	99	0	completed	ai	demo-1797564780000-1797569400000	\N	2026-12-18 08:33:00+05	2026-12-18 10:28:00+05
161	24	26	1	1	12	2026-12-18 15:05:00+05	2	car	10.7	685	685	69	0	completed	form	demo-1797579240000-1797588300000	\N	2026-12-18 12:34:00+05	2026-12-18 15:38:55.714+05
162	18	\N	\N	26	5	2026-12-19 18:15:00+05	1	car	20.6	1180	\N	\N	0	cancelled	ai	demo-1797636360000-1797686100000	rider	2026-12-19 04:26:00+05	2026-12-19 07:34:05.088+05
163	1	33	8	35	75	2026-12-19 15:25:00+05	3	car	9.6	630	630	63	0	completed	ai	demo-1797642900000-1797675900000	\N	2026-12-19 06:15:00+05	2026-12-19 15:49:34.285+05
164	23	31	6	13	57	2026-12-20 07:15:00+05	1	bike	10.2	285	285	29	0	completed	form	demo-1797710160000-1797732900000	\N	2026-12-20 00:56:00+05	2026-12-20 07:53:51.428+05
165	2	\N	\N	2	6	2026-12-20 19:05:00+05	1	bike	9.9	278	\N	\N	0	cancelled	form	demo-1797722280000-1797775500000	rider	2026-12-20 04:18:00+05	2026-12-20 10:28:27.273+05
166	21	28	3	20	27	2026-12-20 11:55:00+05	2	car	5.7	435	435	44	0	completed	form	demo-1797724740000-1797749700000	\N	2026-12-20 04:59:00+05	2026-12-20 12:16:12.857+05
167	1	35	10	2	67	2026-12-20 21:25:00+05	3	car	21.0	1200	1200	120	0	completed	form	demo-1797733620000-1797783900000	\N	2026-12-20 07:27:00+05	2026-12-20 22:11:00+05
168	9	33	8	70	26	2026-12-21 11:00:00+05	1	car	16.0	950	950	95	0	completed	form	demo-1797781320000-1797832800000	\N	2026-12-20 20:42:00+05	2026-12-21 11:44:17.142+05
169	16	34	9	18	38	2026-12-21 10:05:00+05	1	bike	6.5	203	203	21	0	completed	form	demo-1797795540000-1797829500000	\N	2026-12-21 00:39:00+05	2026-12-21 10:26:55.714+05
170	18	26	1	23	14	2026-12-21 16:50:00+05	2	car	15.0	900	900	90	0	completed	form	demo-1797831000000-1797853800000	\N	2026-12-21 10:30:00+05	2026-12-21 17:26:08.571+05
171	2	31	6	4	30	2026-12-22 08:25:00+05	1	bike	3.5	137	137	14	0	completed	form	demo-1797884220000-1797909900000	\N	2026-12-22 01:17:00+05	2026-12-22 08:45:30+05
172	15	26	1	51	5	2026-12-22 17:15:00+05	1	car	14.4	870	870	87	0	completed	ai	demo-1797894180000-1797941700000	\N	2026-12-22 04:03:00+05	2026-12-22 18:00:51.428+05
173	8	26	1	63	56	2026-12-22 10:00:00+05	1	car	51.0	2700	2700	270	0	completed	form	demo-1797895620000-1797915600000	\N	2026-12-22 04:27:00+05	2026-12-22 11:58:17.142+05
174	2	\N	\N	11	48	2026-12-22 11:00:00+05	1	bike	12.3	331	\N	\N	0	cancelled	form	demo-1797915720000-1797919200000	rider	2026-12-22 10:02:00+05	2026-12-22 10:44:21.416+05
175	16	32	7	3	28	2026-12-23 08:15:00+05	1	car	12.9	795	795	80	0	completed	form	demo-1797972180000-1797995700000	\N	2026-12-23 01:43:00+05	2026-12-23 08:53:38.571+05
176	1	29	4	33	70	2026-12-23 16:30:00+05	1	car	19.9	1145	1145	115	0	completed	form	demo-1797998160000-1798025400000	\N	2026-12-23 08:56:00+05	2026-12-23 17:11:38.571+05
177	18	\N	\N	40	68	2026-12-23 21:30:00+05	2	car	7.3	515	\N	\N	0	cancelled	ai	demo-1798021920000-1798043400000	no_driver	2026-12-23 15:32:00+05	2026-12-23 21:45:00+05
178	1	34	9	35	13	2026-12-23 19:35:00+05	1	bike	8.1	239	239	24	0	completed	ai	demo-1798032240000-1798036500000	\N	2026-12-23 18:24:00+05	2026-12-23 20:01:21.428+05
179	2	28	3	22	26	2026-12-24 07:55:00+05	1	car	39.7	2135	2135	214	0	completed	form	demo-1798045560000-1798080900000	\N	2026-12-23 22:06:00+05	2026-12-24 09:27:04.285+05
180	3	27	2	60	78	2026-12-24 07:10:00+05	1	bike	14.2	373	373	38	0	completed	form	demo-1798046460000-1798078200000	\N	2026-12-23 22:21:00+05	2026-12-24 07:50:25.714+05
181	2	\N	\N	57	18	2026-12-24 21:35:00+05	1	car	1.4	220	\N	\N	0	cancelled	form	demo-1798077120000-1798130100000	rider	2026-12-24 06:52:00+05	2026-12-24 11:58:33.936+05
182	16	33	8	68	38	2026-12-25 10:55:00+05	2	car	22.8	1290	1290	129	0	completed	form	demo-1798124220000-1798178100000	\N	2026-12-24 19:57:00+05	2026-12-25 11:53:51.428+05
183	2	29	4	18	28	2026-12-25 09:15:00+05	3	car	13.6	830	830	83	0	completed	ai	demo-1798129320000-1798172100000	\N	2026-12-24 21:22:00+05	2026-12-25 09:53:08.571+05
184	9	29	4	35	69	2026-12-25 19:55:00+05	1	car	28.4	1570	1570	157	0	completed	form	demo-1798178040000-1798210500000	\N	2026-12-25 10:54:00+05	2026-12-25 21:01:51.428+05
185	1	30	5	23	70	2026-12-25 19:45:00+05	1	car	25.5	1425	1425	143	0	completed	ai	demo-1798199580000-1798209900000	\N	2026-12-25 16:53:00+05	2026-12-25 20:49:38.571+05
186	2	\N	\N	18	26	2026-12-26 08:05:00+05	3	car	10.0	650	\N	\N	0	cancelled	ai	demo-1798232520000-1798254300000	no_driver	2026-12-26 02:02:00+05	2026-12-26 08:20:00+05
187	5	\N	\N	22	2	2026-12-26 09:50:00+05	2	car	27.5	1525	\N	\N	0	cancelled	form	demo-1798254120000-1798260600000	rider	2026-12-26 08:02:00+05	2026-12-26 08:38:54.379+05
188	1	\N	\N	35	68	2026-12-26 19:25:00+05	2	car	22.0	1250	\N	\N	0	cancelled	ai	demo-1798284480000-1798295100000	rider	2026-12-26 16:28:00+05	2026-12-26 18:48:39.329+05
189	10	33	8	65	36	2026-12-27 08:45:00+05	2	car	12.0	750	750	75	0	completed	ai	demo-1798295940000-1798343100000	\N	2026-12-26 19:39:00+05	2026-12-27 09:10:42.857+05
190	1	28	3	63	40	2026-12-27 08:15:00+05	1	car	31.5	1725	1725	173	0	completed	form	demo-1798298460000-1798341300000	\N	2026-12-26 20:21:00+05	2026-12-27 09:34:30+05
191	20	30	5	32	70	2026-12-27 17:20:00+05	1	car	20.7	1185	1185	119	0	completed	ai	demo-1798327740000-1798374000000	\N	2026-12-27 04:29:00+05	2026-12-27 18:17:21.428+05
192	19	35	10	3	23	2026-12-27 08:25:00+05	2	car	2.8	290	290	29	0	completed	form	demo-1798327920000-1798341900000	\N	2026-12-27 04:32:00+05	2026-12-27 08:40:00+05
193	23	28	3	56	69	2026-12-27 21:00:00+05	2	car	40.5	2175	2175	218	0	completed	ai	demo-1798365300000-1798387200000	\N	2026-12-27 14:55:00+05	2026-12-27 22:27:47.142+05
194	9	32	7	78	18	2026-12-28 20:35:00+05	1	car	9.7	635	635	64	0	completed	form	demo-1798460880000-1798472100000	\N	2026-12-28 17:28:00+05	2026-12-28 20:54:47.142+05
195	18	32	7	65	30	2026-12-29 08:10:00+05	2	car	19.2	1110	1110	111	0	completed	ai	demo-1798469280000-1798513800000	\N	2026-12-28 19:48:00+05	2026-12-29 08:54:08.571+05
196	24	29	4	35	4	2026-12-29 15:30:00+05	1	car	4.9	395	395	40	0	completed	form	demo-1798505940000-1798540200000	\N	2026-12-29 05:59:00+05	2026-12-29 15:48:30+05
197	11	34	9	23	75	2026-12-29 17:55:00+05	1	bike	10.9	300	300	30	0	completed	form	demo-1798520160000-1798548900000	\N	2026-12-29 09:56:00+05	2026-12-29 18:22:21.428+05
198	1	28	3	48	75	2026-12-29 16:50:00+05	1	car	13.4	820	820	82	0	completed	form	demo-1798527360000-1798545000000	\N	2026-12-29 11:56:00+05	2026-12-29 17:32:42.857+05
199	3	26	1	26	70	2026-12-30 17:55:00+05	3	car	16.0	950	950	95	0	completed	ai	demo-1798602180000-1798635300000	\N	2026-12-30 08:43:00+05	2026-12-30 18:37:17.142+05
200	16	29	4	35	18	2026-12-30 18:10:00+05	1	car	5.6	430	430	43	0	completed	form	demo-1798612740000-1798636200000	\N	2026-12-30 11:39:00+05	2026-12-30 18:31:00+05
201	16	\N	\N	65	26	2027-01-01 13:00:00+05	2	car	4.2	360	\N	\N	0	requested	ai	demo-1798663372203-1798790400000	\N	2026-12-31 01:42:52.203+05	2026-12-31 01:42:52.203+05
202	10	\N	\N	70	56	2027-01-01 06:00:00+05	3	car	35.7	1935	\N	\N	0	requested	ai	demo-1798663492203-1798765200000	\N	2026-12-31 01:44:52.203+05	2026-12-31 01:44:52.203+05
203	19	\N	\N	69	2	2027-01-01 19:00:00+05	4	car	30.5	1675	\N	\N	0	requested	form	demo-1798663672203-1798812000000	\N	2026-12-31 01:47:52.203+05	2026-12-31 01:47:52.203+05
204	1	26	1	4	38	2027-01-01 17:00:00+05	2	car	4.8	390	\N	\N	0	accepted	form	demo-1798663792203-1798804800000	\N	2026-12-31 01:49:52.203+05	2026-12-31 02:03:00.861+05
205	5	\N	\N	14	23	2026-12-31 03:50:00+05	1	car	15.0	900	\N	\N	0	requested	form	demo-1798664392203-1798671000000	\N	2026-12-31 01:59:52.203+05	2026-12-31 01:59:52.203+05
206	8	\N	\N	6	28	2026-12-31 05:35:00+05	1	bike	20.7	516	\N	\N	0	requested	ai	demo-1798664572203-1798677300000	\N	2026-12-31 02:02:52.203+05	2026-12-31 02:02:52.203+05
207	13	\N	\N	11	35	2027-01-01 11:00:00+05	1	bike	3.1	129	\N	\N	0	requested	form	demo-1798665532203-1798783200000	\N	2026-12-31 02:18:52.203+05	2026-12-31 02:18:52.203+05
208	2	27	2	18	27	2027-01-01 09:30:00+05	1	bike	10.5	291	\N	\N	0	accepted	ai	demo-1798665892203-1798777800000	\N	2026-12-31 02:24:52.203+05	2026-12-31 02:27:14.236+05
\.


--
-- Data for Name: schema_migrations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.schema_migrations (version, applied_at) FROM stdin;
001_places.sql	2026-12-31 02:32:51.801055+05
002_accounts.sql	2026-12-31 02:32:51.801055+05
003_rides.sql	2026-12-31 02:32:51.801055+05
004_ai_chat.sql	2026-12-31 02:32:51.801055+05
\.


--
-- Data for Name: sessions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sessions (id, user_id, token_hash, created_at, expires_at) FROM stdin;
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.users (id, full_name, email, phone, password_hash, role, is_active, created_at) FROM stdin;
1	Ayesha Tariq	ayesha.tariq@example.com	0300-0000001	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-02 12:00:00+05
2	Hamza Rauf	hamza.rauf@example.com	0300-0000002	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-20 17:00:00+05
3	Zainab Qureshi	zainab.qureshi@example.com	0300-0000003	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-19 11:00:00+05
4	Saad Mirza	saad.mirza@example.com	0300-0000004	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-19 20:00:00+05
5	Hira Javed	hira.javed@example.com	0300-0000005	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-11 08:00:00+05
6	Danish Iqbal	danish.iqbal@example.com	0300-0000006	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-24 17:00:00+05
7	Mahnoor Sheikh	mahnoor.sheikh@example.com	0300-0000007	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-06 09:00:00+05
8	Usama Bhatti	usama.bhatti@example.com	0300-0000008	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-17 12:00:00+05
9	Iqra Nadeem	iqra.nadeem@example.com	0300-0000009	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-05 21:00:00+05
10	Fahad Kiyani	fahad.kiyani@example.com	0300-0000010	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-26 08:00:00+05
11	Sana Waheed	sana.waheed@example.com	0300-0000011	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-16 12:00:00+05
12	Taha Rizwan	taha.rizwan@example.com	0300-0000012	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-14 22:00:00+05
13	Laiba Akhtar	laiba.akhtar@example.com	0300-0000013	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-05 19:00:00+05
14	Omer Farid	omer.farid@example.com	0300-0000014	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-12 12:00:00+05
15	Maryam Siddiqui	maryam.siddiqui@example.com	0300-0000015	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-04 12:00:00+05
16	Junaid Awan	junaid.awan@example.com	0300-0000016	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-20 20:00:00+05
17	Nimra Yousaf	nimra.yousaf@example.com	0300-0000017	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-11 21:00:00+05
18	Haris Mughal	haris.mughal@example.com	0300-0000018	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-23 08:00:00+05
19	Areeba Latif	areeba.latif@example.com	0300-0000019	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-09 19:00:00+05
20	Shayan Butt	shayan.butt@example.com	0300-0000020	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-16 13:00:00+05
21	Komal Zafar	komal.zafar@example.com	0300-0000021	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-03 18:00:00+05
22	Waleed Anjum	waleed.anjum@example.com	0300-0000022	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-22 13:00:00+05
23	Rabia Hanif	rabia.hanif@example.com	0300-0000023	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-26 22:00:00+05
24	Talha Sohail	talha.sohail@example.com	0300-0000024	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-10-17 22:00:00+05
25	Eman Rashid	eman.rashid@example.com	0300-0000025	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	rider	t	2026-09-11 12:00:00+05
26	Kashif Gill	kashif.gill@example.com	0300-0000051	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-30 10:00:00+05
27	Naveed Lodhi	naveed.lodhi@example.com	0300-0000052	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-03 17:00:00+05
28	Rizwan Satti	rizwan.satti@example.com	0300-0000053	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-09 19:00:00+05
29	Asif Gondal	asif.gondal@example.com	0300-0000054	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-24 14:00:00+05
30	Imtiaz Raja	imtiaz.raja@example.com	0300-0000055	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-29 19:00:00+05
31	Zubair Khattak	zubair.khattak@example.com	0300-0000056	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-15 16:00:00+05
32	Waqas Haider	waqas.haider@example.com	0300-0000057	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-20 22:00:00+05
33	Faisal Janjua	faisal.janjua@example.com	0300-0000058	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-10-07 08:00:00+05
34	Adeel Minhas	adeel.minhas@example.com	0300-0000059	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-10-17 09:00:00+05
35	Sajid Kayani	sajid.kayani@example.com	0300-0000060	scrypt$32768$8$3$7z3Uh0omCbazsNlDsaMeZg==$ZxTfSotec/2fZa/VAkHF5qyO6UUF3w7vjcSsJzr/LT4=	driver	t	2026-09-04 21:00:00+05
\.


--
-- Data for Name: vehicles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.vehicles (id, driver_id, type, model, color, plate, seats) FROM stdin;
1	26	car	Suzuki Alto	White	ISB-1001	4
2	27	bike	Honda CD 70	Red	ISB-1002	1
3	28	car	Toyota Corolla	Silver	ISB-1003	4
4	29	car	Suzuki Cultus	Grey	ISB-1004	4
5	30	car	Honda City	Black	ISB-1005	4
6	31	bike	Yamaha YBR 125	Black	ISB-1006	1
7	32	car	Suzuki Wagon R	Blue	ISB-1007	4
8	33	car	KIA Picanto	White	ISB-1008	3
9	34	bike	Honda CG 125	Black	ISB-1009	1
10	35	car	Toyota Yaris	White	ISB-1010	4
\.


--
-- Name: ai_conversations_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ai_conversations_id_seq', 1, false);


--
-- Name: ai_messages_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ai_messages_id_seq', 1, false);


--
-- Name: ai_tool_calls_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ai_tool_calls_id_seq', 1, false);


--
-- Name: locations_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.locations_id_seq', 82, true);


--
-- Name: ride_events_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ride_events_id_seq', 710, true);


--
-- Name: rides_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.rides_id_seq', 208, true);


--
-- Name: sessions_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.sessions_id_seq', 1, false);


--
-- Name: users_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.users_id_seq', 35, true);


--
-- Name: vehicles_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.vehicles_id_seq', 10, true);


--
-- Name: ai_conversations ai_conversations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_conversations
    ADD CONSTRAINT ai_conversations_pkey PRIMARY KEY (id);


--
-- Name: ai_messages ai_messages_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_messages
    ADD CONSTRAINT ai_messages_pkey PRIMARY KEY (id);


--
-- Name: ai_tool_calls ai_tool_calls_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_tool_calls
    ADD CONSTRAINT ai_tool_calls_pkey PRIMARY KEY (id);


--
-- Name: driver_profiles driver_profiles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.driver_profiles
    ADD CONSTRAINT driver_profiles_pkey PRIMARY KEY (user_id);


--
-- Name: location_aliases location_aliases_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.location_aliases
    ADD CONSTRAINT location_aliases_pkey PRIMARY KEY (alias);


--
-- Name: locations locations_name_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.locations
    ADD CONSTRAINT locations_name_key UNIQUE (name);


--
-- Name: locations locations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.locations
    ADD CONSTRAINT locations_pkey PRIMARY KEY (id);


--
-- Name: ride_events ride_events_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ride_events
    ADD CONSTRAINT ride_events_pkey PRIMARY KEY (id);


--
-- Name: rides rides_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.rides
    ADD CONSTRAINT rides_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: sessions sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sessions
    ADD CONSTRAINT sessions_pkey PRIMARY KEY (id);


--
-- Name: sessions sessions_token_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sessions
    ADD CONSTRAINT sessions_token_hash_key UNIQUE (token_hash);


--
-- Name: users users_email_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_unique UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (id);


--
-- Name: vehicles vehicles_driver_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT vehicles_driver_id_key UNIQUE (driver_id);


--
-- Name: vehicles vehicles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT vehicles_pkey PRIMARY KEY (id);


--
-- Name: vehicles vehicles_plate_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT vehicles_plate_unique UNIQUE (plate);


--
-- Name: ai_conversations_by_rider; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ai_conversations_by_rider ON public.ai_conversations USING btree (rider_id, id);


--
-- Name: ai_messages_one_answer; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ai_messages_one_answer ON public.ai_messages USING btree (answers);


--
-- Name: ai_messages_request_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX ai_messages_request_key ON public.ai_messages USING btree (conversation_id, request_key);


--
-- Name: ai_tool_calls_by_message; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ai_tool_calls_by_message ON public.ai_tool_calls USING btree (message_id);


--
-- Name: ride_events_by_ride; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ride_events_by_ride ON public.ride_events USING btree (ride_id);


--
-- Name: rides_by_driver; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX rides_by_driver ON public.rides USING btree (driver_id, pickup_at);


--
-- Name: rides_no_duplicates; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX rides_no_duplicates ON public.rides USING btree (rider_id, pickup_id, dropoff_id, pickup_at) WHERE (status = ANY (ARRAY['requested'::text, 'accepted'::text, 'started'::text]));


--
-- Name: rides_one_started; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX rides_one_started ON public.rides USING btree (driver_id) WHERE (status = 'started'::text);


--
-- Name: rides_open; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX rides_open ON public.rides USING btree (pickup_at) WHERE (status = 'requested'::text);


--
-- Name: rides_request_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX rides_request_key ON public.rides USING btree (rider_id, request_key);


--
-- Name: ai_conversations ai_conversations_rider_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_conversations
    ADD CONSTRAINT ai_conversations_rider_id_fkey FOREIGN KEY (rider_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: ai_messages ai_messages_answers_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_messages
    ADD CONSTRAINT ai_messages_answers_fkey FOREIGN KEY (answers) REFERENCES public.ai_messages(id) ON DELETE CASCADE;


--
-- Name: ai_messages ai_messages_conversation_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_messages
    ADD CONSTRAINT ai_messages_conversation_id_fkey FOREIGN KEY (conversation_id) REFERENCES public.ai_conversations(id) ON DELETE CASCADE;


--
-- Name: ai_messages ai_messages_ride_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_messages
    ADD CONSTRAINT ai_messages_ride_id_fkey FOREIGN KEY (ride_id) REFERENCES public.rides(id);


--
-- Name: ai_tool_calls ai_tool_calls_message_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ai_tool_calls
    ADD CONSTRAINT ai_tool_calls_message_id_fkey FOREIGN KEY (message_id) REFERENCES public.ai_messages(id) ON DELETE CASCADE;


--
-- Name: driver_profiles driver_profiles_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.driver_profiles
    ADD CONSTRAINT driver_profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: location_aliases location_aliases_location_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.location_aliases
    ADD CONSTRAINT location_aliases_location_id_fkey FOREIGN KEY (location_id) REFERENCES public.locations(id) ON DELETE CASCADE;


--
-- Name: ride_events ride_events_changed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ride_events
    ADD CONSTRAINT ride_events_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.users(id);


--
-- Name: ride_events ride_events_ride_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ride_events
    ADD CONSTRAINT ride_events_ride_id_fkey FOREIGN KEY (ride_id) REFERENCES public.rides(id) ON DELETE CASCADE;


--
-- Name: rides rides_driver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.rides
    ADD CONSTRAINT rides_driver_id_fkey FOREIGN KEY (driver_id) REFERENCES public.users(id);


--
-- Name: rides rides_dropoff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.rides
    ADD CONSTRAINT rides_dropoff_id_fkey FOREIGN KEY (dropoff_id) REFERENCES public.locations(id);


--
-- Name: rides rides_pickup_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.rides
    ADD CONSTRAINT rides_pickup_id_fkey FOREIGN KEY (pickup_id) REFERENCES public.locations(id);


--
-- Name: rides rides_rider_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.rides
    ADD CONSTRAINT rides_rider_id_fkey FOREIGN KEY (rider_id) REFERENCES public.users(id);


--
-- Name: rides rides_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.rides
    ADD CONSTRAINT rides_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.vehicles(id);


--
-- Name: sessions sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sessions
    ADD CONSTRAINT sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: vehicles vehicles_driver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT vehicles_driver_id_fkey FOREIGN KEY (driver_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- PostgreSQL database dump complete
--

\unrestrict cVa3hR1cSEeJnJIPtqmCEloiwh9CbBKVvO16RHcseeOHJOHjDKKt5W2JTHbFHJk

