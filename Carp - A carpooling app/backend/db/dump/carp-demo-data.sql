--
-- PostgreSQL database dump
--

\restrict 7EJlOldQbkbnPZXBg9NpucNyC9phqcvoTgTDaJdbcfVkFfdCMee9dqD5uwAuRta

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
    offers jsonb DEFAULT '[]'::jsonb NOT NULL,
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
-- Name: driver_positions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.driver_positions (
    driver_id integer NOT NULL,
    latitude double precision NOT NULL,
    longitude double precision NOT NULL,
    saved_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT driver_positions_latitude_check CHECK (((latitude >= ('-90'::integer)::double precision) AND (latitude <= (90)::double precision))),
    CONSTRAINT driver_positions_longitude_check CHECK (((longitude >= ('-180'::integer)::double precision) AND (longitude <= (180)::double precision)))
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
-- Name: offers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.offers (
    id integer NOT NULL,
    driver_id integer NOT NULL,
    pickup_id integer NOT NULL,
    dropoff_id integer NOT NULL,
    pickup_at timestamp with time zone NOT NULL,
    withdrawn_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT offers_different_places CHECK ((pickup_id <> dropoff_id))
);


--
-- Name: offers_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.offers ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.offers_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: password_resets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.password_resets (
    id integer NOT NULL,
    user_id integer NOT NULL,
    code_hash text NOT NULL,
    tries integer DEFAULT 0 NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    expires_at timestamp with time zone NOT NULL
);


--
-- Name: password_resets_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.password_resets ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.password_resets_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- Name: ratings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ratings (
    ride_id integer NOT NULL,
    rated_by integer NOT NULL,
    rated_user integer NOT NULL,
    stars integer NOT NULL,
    comment text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ratings_not_yourself CHECK ((rated_by <> rated_user)),
    CONSTRAINT ratings_stars_check CHECK (((stars >= 1) AND (stars <= 5)))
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
    expires_at timestamp with time zone NOT NULL,
    push_id text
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
-- Name: user_ratings; Type: VIEW; Schema: public; Owner: -
--

CREATE VIEW public.user_ratings AS
 SELECT rated_user AS user_id,
    round(avg(stars), 1) AS average,
    count(*) AS count
   FROM public.ratings
  GROUP BY rated_user;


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
    is_current boolean DEFAULT true NOT NULL,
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

COPY public.ai_messages (id, conversation_id, sender, text, choices, ride_id, request_key, answers, created_at, offers) FROM stdin;
\.


--
-- Data for Name: ai_tool_calls; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ai_tool_calls (id, message_id, tool, input, result, succeeded, milliseconds, model, created_at) FROM stdin;
\.


--
-- Data for Name: driver_positions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.driver_positions (driver_id, latitude, longitude, saved_at) FROM stdin;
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
multi gardens	1
multi garden	1
naval complex	11
paf complex	12
e-11 markaz	13
gulshan e sehat	25
super market	29
supermarket	29
jinnah super	34
jinnah super market	34
ayub market	39
tariq market	44
melody	60
melody market	60
melody food park	60
sitara market	65
sitara	65
karachi company	75
g-13 markaz	91
sabzi mandi	141
fruit market	141
sabzi mandi islamabad	141
jinnah avenue	162
aabpara	163
abpara	163
aabpara chowk	163
kohsar	164
comsats	165
cui	165
ciit	165
comsats university islamabad	165
comsats park road	165
nust university	166
h-12	166
national university of sciences and technology	166
qau	167
quaid e azam university	167
quaid i azam	167
quaid e azam	167
iiui	168
islamic university	168
bahria uni	169
air uni	170
fast	171
fast nuces	171
nuces	171
numl university	172
national university of modern languages	172
aiou	173
open university	173
allama iqbal university	173
pims	174
shifa	175
shifa hospital	175
polyclinic	176
poly clinic	176
centaurus	177
the centaurus	177
safa gold	178
safa mall	178
giga	179
gigamall	179
faisal masjid	180
shah faisal masjid	180
shah faisal mosque	180
f-9 park	181
fatima jinnah park	181
daman koh	182
saidpur	183
zoo	184
marghazar zoo	184
chiriya ghar	184
monument	185
shakarparian	185
lok virsa	186
lake view	187
rawal lake	187
rawal dam	187
noorpur shahan	188
embassy	189
pak secretariat	190
parliament	190
parliament house	190
red zone	190
constitution avenue	190
convention center	191
jinnah convention centre	191
serena	192
zero point interchange	193
rawal dam chowk	194
airport	195
islamabad airport	195
new airport	195
faizabad interchange	196
faizabad adda	196
golra more	197
golra mod	197
tarnol phatak	198
tarlai kalan	200
tramri	201
taramri	201
taramri chowk	201
barakahu	202
bara kahu	202
banigala	203
ghauri	204
koral	205
pwd	207
pwd colony	207
dha 2	208
f-18	209
f-19	210
fazaia housing society	210
fazaia tarnol	210
top city	211
topcity	211
multi residencia	216
shah allah ditta caves	218
golra	219
golra shareef	219
golra sharif darbar	219
26 number	221
chungi number 26	221
26 no chungi	221
peshawar more	222
peshawar mod	222
peshawar morr	222
shahzad town	225
kuri village	227
bahria enclave islamabad	228
parkview city	229
park view	229
khanna	233
khana pul	233
khanna bridge	233
alipur	235
ali pur farash	235
ghauri phase 1	237
ghauri town 1	237
ghauri 1	237
ghauri phase 2	238
ghauri town 2	238
ghauri 2	238
ghauri phase 3	239
ghauri town 3	239
ghauri 3	239
ghauri phase 4a	240
ghauri town 4a	240
ghauri 4a	240
ghauri phase 4b	241
ghauri town 4b	241
ghauri 4b	241
ghauri phase 4c	242
ghauri town 4c	242
ghauri 4c	242
ghauri phase 5	243
ghauri town 5	243
ghauri 5	243
ghauri phase 5a	244
ghauri town 5a	244
ghauri 5a	244
ghauri phase 5b	245
ghauri town 5b	245
ghauri 5b	245
ghauri phase 7	246
ghauri town 7	246
ghauri 7	246
national police foundation	250
police foundation o-9	250
o-9	250
o9	250
doctors town	251
doctors society	251
doctors colony	251
cbr	252
agochs society	253
soan	254
soan gardens	254
sowan garden	254
sawan garden	254
swan garden	254
jinnah gardens	255
jinnah garden phase 1	255
river gardens	256
zaraj housing society	258
humak	259
model town	259
dha 1	260
dha 3	261
dha 4	262
dha 5	263
bahria phase 4	266
civic center	266
civic centre	266
bahria 4	266
bahria town 4	266
bahria phase 7	267
bahria 7	267
bahria town 7	267
bahria phase 8	268
bahria 8	268
bahria town 8	268
sadar	269
saddar pindi	269
pindi saddar	269
saddar rawalpindi	269
raja bazar	270
commercial	271
sixth road	273
railway station	274
pindi station	274
train station	274
pir wadhai	275
pirwadhai	275
pirwadhai adda	275
cricket stadium	276
pindi stadium	276
stadium	276
ayub park	277
scheme 3	278
chaklala 3	278
scheme 1	293
chaklala 1	293
scheme 2	294
chaklala 2	294
chaklala cantonment	295
chaklala garrison	295
bahria phase 1	296
bahria 1	296
bahria town 1	296
bahria phase 2	297
bahria 2	297
bahria town 2	297
bahria phase 3	298
bahria 3	298
bahria town 3	298
bahria phase 5	299
bahria 5	299
bahria town 5	299
bahria phase 6	300
bahria 6	300
bahria town 6	300
bahria overseas	301
bahria town overseas	301
overseas enclave	301
bahria greens	301
garden city	302
intellectual village	303
airport society	306
airport housing	306
airport housing scheme	306
airport society sector 1	307
airport housing sector 1	307
airport housing society 1	307
airport society 1	307
airport society sector 2	308
airport housing sector 2	308
airport housing society 2	308
airport society 2	308
airport society sector 3	309
airport housing sector 3	309
airport housing society 3	309
airport society 3	309
airport society sector 4	310
airport housing sector 4	310
airport housing society 4	310
airport society 4	310
gulraiz housing society	311
gulraiz housing scheme	311
gulraiz colony	311
gulraiz 2	312
gulraiz 3	313
gulraiz 4	314
gulraiz 5	315
gulraiz 6	316
gulbahar	318
gulzar quaid	320
fazal town 1	324
fazal town 2	325
gangal	327
kutchery	332
kachehri	332
kachehri chowk	332
katcheri	332
jinnah park rawalpindi	333
lal kurti	335
tench bhata	336
tench	336
lalazar colony	337
lala zar	337
dheri hasanabad	339
dhok sayedan	343
shaley valley	346
misrial road	347
misryal	347
chur chowk	348
dhamial camp	353
mehr ali shah town	354
adyala road	355
adiala	355
adyala	355
gulshanabad	356
gulshan abad adiala road	356
samar zar	357
samarzar housing society	357
snobar city	358
sanober city	358
pgshf colony	359
khayaban sir syed	360
katarian	362
new katarian market	362
pindora chungi	363
satellite town rawalpindi	364
asghar mall chowk	366
asghar mall road	366
affandi colony	367
shamsabad stop	368
sadiqabad rawalpindi	371
muslim town rawalpindi	372
khurram colony muslim town	373
waris khan stop	375
liaqat bagh	378
liaquat bagh chowk	378
marir hassan	379
mareer chowk	379
marrir chowk	379
banni chowk	380
gawal mandi	382
holy family	383
bbh	384
benazir hospital	384
rawalpindi general hospital	384
dhq	385
dhq hospital rawalpindi	385
cmh	386
combined military hospital	386
mh rawalpindi	387
fauji foundation	388
fauji hospital	388
ric	389
institute of cardiology	389
ric hospital	389
arid	390
arid university	390
uaar	390
pmas arid agriculture university	390
barani university	390
fjwu	391
fatima jinnah university	391
silver city housing scheme	392
taj residentia	393
alharam city	394
smart city	395
\.


--
-- Data for Name: locations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.locations (id, name, area, city, latitude, longitude) FROM stdin;
1	B-17 (Multi Gardens)	B-17	Islamabad	33.6904	72.8286
2	C-14	C-14	Islamabad	33.697	72.9036
3	D-12 Markaz	D-12	Islamabad	33.7018	72.9486
4	D-12/1	D-12	Islamabad	33.6968	72.9471
5	D-12/2	D-12	Islamabad	33.703	72.9415
6	D-12/3	D-12	Islamabad	33.7059	72.9514
7	D-12/4	D-12	Islamabad	33.7013	72.9554
8	D-17	D-17	Islamabad	33.6571	72.8546
9	D-18	D-18	Islamabad	33.6504	72.8456
10	E-7	E-7	Islamabad	33.7268	73.0488
11	E-8	E-8	Islamabad	33.7219	73.0349
12	E-9	E-9	Islamabad	33.7155	73.0201
13	E-11	E-11	Islamabad	33.6972	72.9766
14	E-11/1	E-11	Islamabad	33.6952	72.971
15	E-11/2	E-11	Islamabad	33.701	72.9728
16	E-11/3	E-11	Islamabad	33.7026	72.9777
17	E-11/4	E-11	Islamabad	33.6978	72.9831
18	E-12	E-12	Islamabad	33.6886	72.959
19	E-12/1	E-12	Islamabad	33.6832	72.957
20	E-12/2	E-12	Islamabad	33.6898	72.9523
21	E-12/3	E-12	Islamabad	33.694	72.9609
22	E-12/4	E-12	Islamabad	33.6874	72.9658
23	E-16	E-16	Islamabad	33.6524	72.883
24	E-17	E-17	Islamabad	33.6478	72.8717
25	E-18 (Gulshan-e-Sehat)	E-18	Islamabad	33.6395	72.8539
26	F-5	F-5	Islamabad	33.736	73.0866
27	F-5/1	F-5	Islamabad	33.7331	73.0888
28	F-5/2	F-5	Islamabad	33.7389	73.0843
29	F-6 Markaz	F-6	Islamabad	33.7296	73.0764
30	F-6/1	F-6	Islamabad	33.7243	73.0735
31	F-6/2	F-6	Islamabad	33.7307	73.0685
32	F-6/3	F-6	Islamabad	33.7359	73.0773
33	F-6/4	F-6	Islamabad	33.7282	73.0827
34	F-7 Markaz	F-7	Islamabad	33.7187	73.0545
35	F-7/1	F-7	Islamabad	33.7155	73.0559
36	F-7/2	F-7	Islamabad	33.7213	73.0507
37	F-7/3	F-7	Islamabad	33.7265	73.059
38	F-7/4	F-7	Islamabad	33.7205	73.064
39	F-8 Markaz	F-8	Islamabad	33.7115	73.0396
40	F-8/1	F-8	Islamabad	33.707	73.0362
41	F-8/2	F-8	Islamabad	33.7139	73.0333
42	F-8/3	F-8	Islamabad	33.716	73.043
43	F-8/4	F-8	Islamabad	33.7092	73.0459
44	F-10 Markaz	F-10	Islamabad	33.6959	73.0125
45	F-10/1	F-10	Islamabad	33.686	73.0027
46	F-10/2	F-10	Islamabad	33.6915	73
47	F-10/3	F-10	Islamabad	33.6962	73.0058
48	F-10/4	F-10	Islamabad	33.6893	73.0119
49	F-11 Markaz	F-11	Islamabad	33.6845	72.9887
50	F-11/1	F-11	Islamabad	33.6777	72.9882
51	F-11/2	F-11	Islamabad	33.683	72.9809
52	F-11/3	F-11	Islamabad	33.6885	72.9895
53	F-11/4	F-11	Islamabad	33.6828	72.9958
54	F-15	F-15	Islamabad	33.646	72.9173
55	F-15/1	F-15	Islamabad	33.6402	72.9166
56	F-17	F-17	Islamabad	33.6313	72.8803
57	G-5	G-5	Islamabad	33.7208	73.0983
58	G-5/1	G-5	Islamabad	33.7191	73.1018
59	G-5/2	G-5	Islamabad	33.7231	73.0973
60	G-6 Markaz (Melody)	G-6	Islamabad	33.7168	73.0846
61	G-6/1	G-6	Islamabad	33.7098	73.0835
62	G-6/2	G-6	Islamabad	33.7164	73.079
63	G-6/3	G-6	Islamabad	33.721	73.0883
64	G-6/4	G-6	Islamabad	33.7144	73.0932
65	G-7 Markaz (Sitara Market)	G-7	Islamabad	33.7063	73.0686
66	G-7/1	G-7	Islamabad	33.6999	73.0679
67	G-7/2	G-7	Islamabad	33.7065	73.0624
68	G-7/3	G-7	Islamabad	33.7114	73.0707
69	G-7/4	G-7	Islamabad	33.7048	73.0761
70	G-8 Markaz	G-8	Islamabad	33.6976	73.0496
71	G-8/1	G-8	Islamabad	33.6916	73.0492
72	G-8/2	G-8	Islamabad	33.6972	73.0435
73	G-8/3	G-8	Islamabad	33.7022	73.0526
74	G-8/4	G-8	Islamabad	33.6961	73.0566
75	G-9 Markaz (Karachi Company)	G-9	Islamabad	33.6893	73.0325
76	G-9/1	G-9	Islamabad	33.6828	73.0305
77	G-9/2	G-9	Islamabad	33.6893	73.0265
78	G-9/3	G-9	Islamabad	33.693	73.0358
79	G-9/4	G-9	Islamabad	33.6865	73.0397
80	G-10 Markaz	G-10	Islamabad	33.6767	73.0145
81	G-10/1	G-10	Islamabad	33.6721	73.0127
82	G-10/2	G-10	Islamabad	33.6797	73.0108
83	G-10/3	G-10	Islamabad	33.6849	73.0185
84	G-10/4	G-10	Islamabad	33.6786	73.023
85	G-11 Markaz	G-11	Islamabad	33.6688	72.9989
86	G-11/1	G-11	Islamabad	33.6631	72.9959
87	G-11/2	G-11	Islamabad	33.6706	72.9913
88	G-11/3	G-11	Islamabad	33.6744	72.9999
89	G-11/4	G-11	Islamabad	33.6673	73.0051
90	G-12	G-12	Islamabad	33.6596	72.9808
91	G-13	G-13	Islamabad	33.6503	72.9633
92	G-13/1	G-13	Islamabad	33.6454	72.9611
93	G-13/2	G-13	Islamabad	33.6514	72.9569
94	G-13/3	G-13	Islamabad	33.6556	72.9651
95	G-13/4	G-13	Islamabad	33.6492	72.9699
96	G-14	G-14	Islamabad	33.6419	72.9475
97	G-14/1	G-14	Islamabad	33.6352	72.9438
98	G-14/2	G-14	Islamabad	33.6418	72.9392
99	G-14/3	G-14	Islamabad	33.646	72.9478
100	G-14/4	G-14	Islamabad	33.6409	72.9528
101	G-15 Markaz	G-15	Islamabad	33.6317	72.9241
102	G-15/1	G-15	Islamabad	33.6277	72.9253
103	G-15/2	G-15	Islamabad	33.6326	72.9189
104	G-15/3	G-15	Islamabad	33.6366	72.9228
105	G-15/4	G-15	Islamabad	33.6323	72.9275
106	G-16	G-16	Islamabad	33.6257	72.9158
107	G-16/1	G-16	Islamabad	33.6165	72.9087
108	G-16/2	G-16	Islamabad	33.6232	72.9041
109	G-16/3	G-16	Islamabad	33.6274	72.9127
110	G-16/4	G-16	Islamabad	33.6208	72.9175
111	H-8	H-8	Islamabad	33.6803	73.062
112	H-8/1	H-8	Islamabad	33.6765	73.0602
113	H-8/2	H-8	Islamabad	33.6831	73.0555
114	H-8/4	H-8	Islamabad	33.6807	73.069
115	H-9	H-9	Islamabad	33.6728	73.0444
116	H-9/1	H-9	Islamabad	33.6671	73.0426
117	H-9/4	H-9	Islamabad	33.6714	73.0514
118	H-10	H-10	Islamabad	33.6625	73.0255
119	H-11	H-11	Islamabad	33.6544	73.0092
120	H-11/4	H-11	Islamabad	33.6535	73.0174
121	H-13	H-13	Islamabad	33.6367	72.9755
122	I-8 Markaz	I-8	Islamabad	33.6679	73.0745
123	I-8/1	I-8	Islamabad	33.6611	73.0728
124	I-8/2	I-8	Islamabad	33.6688	73.0667
125	I-8/3	I-8	Islamabad	33.6729	73.076
126	I-8/4	I-8	Islamabad	33.6655	73.0804
127	I-9 Markaz	I-9	Islamabad	33.6577	73.058
128	I-9/1	I-9	Islamabad	33.6518	73.0547
129	I-9/2	I-9	Islamabad	33.6591	73.049
130	I-9/3	I-9	Islamabad	33.6633	73.0576
131	I-9/4	I-9	Islamabad	33.6558	73.0632
132	I-10 Markaz	I-10	Islamabad	33.6477	73.039
133	I-10/1	I-10	Islamabad	33.6424	73.0373
134	I-10/2	I-10	Islamabad	33.6488	73.0307
135	I-10/3	I-10	Islamabad	33.6532	73.0391
136	I-10/4	I-10	Islamabad	33.6467	73.0455
137	I-11	I-11	Islamabad	33.6407	73.0207
138	I-11/1	I-11	Islamabad	33.6338	73.0185
139	I-11/2	I-11	Islamabad	33.6405	73.0139
140	I-11/3	I-11	Islamabad	33.6446	73.0225
141	I-11/4	I-11	Islamabad	33.638	73.0273
142	I-12	I-12	Islamabad	33.6299	73.003
143	I-12/1	I-12	Islamabad	33.6245	73.001
144	I-12/2	I-12	Islamabad	33.6312	72.9963
145	I-12/3	I-12	Islamabad	33.6353	73.0049
146	I-12/4	I-12	Islamabad	33.6287	73.0098
147	I-14	I-14	Islamabad	33.6116	72.9674
148	I-14/1	I-14	Islamabad	33.6047	72.9657
149	I-14/2	I-14	Islamabad	33.6125	72.9599
150	I-14/3	I-14	Islamabad	33.6167	72.9701
151	I-14/4	I-14	Islamabad	33.608	72.9723
152	I-15 Markaz	I-15	Islamabad	33.6014	72.9522
153	I-15/1	I-15	Islamabad	33.5957	72.9492
154	I-15/2	I-15	Islamabad	33.6041	72.9444
155	I-15/3	I-15	Islamabad	33.608	72.9533
156	I-15/4	I-15	Islamabad	33.6012	72.9586
157	I-16	I-16	Islamabad	33.5936	72.9329
158	I-16/1	I-16	Islamabad	33.5865	72.9305
159	I-16/2	I-16	Islamabad	33.595	72.9266
160	I-16/3	I-16	Islamabad	33.5991	72.9342
161	I-16/4	I-16	Islamabad	33.5906	72.9391
162	Blue Area	Blue Area	Islamabad	33.7128	73.063
163	Aabpara Market	Aabpara	Islamabad	33.707	73.0872
164	Kohsar Market	Kohsar	Islamabad	33.7356	73.0783
165	COMSATS University	Park Road	Islamabad	33.6498	73.1549
166	NUST	Srinagar Highway	Islamabad	33.6448	72.9918
167	Quaid-i-Azam University	University Road	Islamabad	33.7458	73.1385
168	International Islamic University	Srinagar Highway	Islamabad	33.6636	73.0266
169	Bahria University	Shangrila Road	Islamabad	33.7156	73.0289
170	Air University	Service Road	Islamabad	33.7139	73.0259
171	FAST University	A.K. Brohi Road	Islamabad	33.6565	73.0164
172	NUML	Khayaban-e-Johar	Islamabad	33.6671	73.0507
173	Allama Iqbal Open University	H-8	Islamabad	33.6824	73.0547
174	PIMS Hospital	Ibn-e-Sina Road	Islamabad	33.7023	73.0525
175	Shifa International Hospital	H-8	Islamabad	33.6759	73.0665
176	Polyclinic Hospital	Blue Area	Islamabad	33.7211	73.0828
177	Centaurus Mall	Blue Area	Islamabad	33.7079	73.0499
178	Safa Gold Mall	Jinnah Super	Islamabad	33.7205	73.0555
179	Giga Mall	G.T. Road	Islamabad	33.5218	73.1557
180	Faisal Mosque	Margalla Hills	Islamabad	33.73	73.0373
181	Fatima Jinnah Park (F-9 Park)	F-9	Islamabad	33.7016	73.0221
182	Daman-e-Koh	Margalla Hills	Islamabad	33.7393	73.0556
183	Saidpur Village	Margalla Hills	Islamabad	33.7425	73.068
184	Islamabad Zoo	Margalla Hills	Islamabad	33.7336	73.0584
185	Pakistan Monument	Shakarparian	Islamabad	33.6932	73.0686
186	Lok Virsa Museum	Shakarparian	Islamabad	33.6886	73.0726
187	Lake View Park	Rawal Lake	Islamabad	33.7164	73.1292
188	Bari Imam	Noorpur Shahan	Islamabad	33.7434	73.1094
189	Diplomatic Enclave	G-5	Islamabad	33.7236	73.1118
190	Secretariat	Red Zone	Islamabad	33.7347	73.0926
191	Convention Centre	Red Zone	Islamabad	33.7134	73.1054
192	Serena Hotel	Red Zone	Islamabad	33.7153	73.1018
193	Zero Point	Islamabad Expressway	Islamabad	33.6943	73.0654
194	Rawal Chowk	Murree Road	Islamabad	33.689	73.1104
195	Islamabad International Airport	Fateh Jang Road	Islamabad	33.5515	72.8256
196	Faizabad	Murree Road	Islamabad	33.6622	73.0834
197	Golra Mor	G.T. Road	Islamabad	33.6248	72.9715
198	Tarnol	G.T. Road	Islamabad	33.6509	72.9104
199	Chak Shahzad	Park Road	Islamabad	33.6643	73.14
200	Tarlai	Lehtrar Road	Islamabad	33.6412	73.1536
201	Tramri Chowk	Lehtrar Road	Islamabad	33.6427	73.1601
202	Bhara Kahu	Murree Road	Islamabad	33.7381	73.1855
203	Bani Gala	Bani Gala	Islamabad	33.7101	73.1536
204	Ghauri Town	Islamabad Expressway	Islamabad	33.6225	73.1433
205	Koral Chowk	Islamabad Expressway	Islamabad	33.6056	73.1312
206	Gulberg Greens	Islamabad Expressway	Islamabad	33.6077	73.1673
207	PWD Housing Society	Islamabad Expressway	Islamabad	33.5713	73.1448
208	DHA Phase 2	G.T. Road	Islamabad	33.5273	73.1606
209	Faisal Town	G.T. Road	Islamabad	33.6082	72.8737
210	Fazaia Housing Scheme	Fateh Jang Road	Islamabad	33.6046	72.8436
211	Top City-1	Srinagar Highway	Islamabad	33.5767	72.8683
212	Mumtaz City	Srinagar Highway	Islamabad	33.5882	72.8567
213	University Town	Srinagar Highway	Islamabad	33.5852	72.8835
214	Airport Enclave	Srinagar Highway	Islamabad	33.5934	72.8545
215	Faisal Hills	G.T. Road	Islamabad	33.7086	72.8095
216	Multi Residencia and Orchards	G.T. Road	Islamabad	33.7243	72.7047
217	Nova City	Fateh Jang Road	Islamabad	33.5658	72.7587
218	Shah Allah Ditta	D-12	Islamabad	33.7124	72.9181
219	Golra Sharif	E-11	Islamabad	33.6925	72.9794
220	Jhangi Syedan	G.T. Road	Islamabad	33.6204	72.9406
221	26 Number Chungi	G.T. Road	Islamabad	33.6319	72.9386
222	Peshawar Mor	Srinagar Highway	Islamabad	33.685	73.047
223	Pir Sohawa	Margalla Hills	Islamabad	33.7841	73.1102
224	Rawal Town	Park Road	Islamabad	33.6848	73.1168
225	Shehzad Town	Park Road	Islamabad	33.672	73.1406
226	Park Enclave	Park Road	Islamabad	33.673	73.154
227	Kuri	Kuri Road	Islamabad	33.6815	73.1786
228	Bahria Enclave	Kuri Road	Islamabad	33.6878	73.2304
229	Park View City	Malot Road	Islamabad	33.7187	73.2112
230	Sohan	Islamabad Expressway	Islamabad	33.6601	73.0968
231	Iqbal Town	Islamabad Expressway	Islamabad	33.6547	73.0976
232	Shakrial	Islamabad Expressway	Islamabad	33.6391	73.0998
233	Khanna Pul	Islamabad Expressway	Islamabad	33.6297	73.1123
234	Burma Town	Lehtrar Road	Islamabad	33.6402	73.1232
235	Ali Pur	Lehtrar Road	Islamabad	33.6434	73.1846
236	Thanda Pani	Lehtrar Road	Islamabad	33.6524	73.2258
237	Ghauri Town Phase 1	Ghauri Town	Islamabad	33.623	73.1249
238	Ghauri Town Phase 2	Ghauri Town	Islamabad	33.6185	73.1263
239	Ghauri Town Phase 3	Ghauri Town	Islamabad	33.6159	73.1289
240	Ghauri Town Phase 4A	Ghauri Town	Islamabad	33.6178	73.1345
241	Ghauri Town Phase 4B	Ghauri Town	Islamabad	33.6192	73.1428
242	Ghauri Town Phase 4C	Ghauri Town	Islamabad	33.625	73.1528
243	Ghauri Town Phase 5	Ghauri Town	Islamabad	33.6118	73.1313
244	Ghauri Town Phase 5A	Ghauri Town	Islamabad	33.6153	73.1379
245	Ghauri Town Phase 5B	Ghauri Town	Islamabad	33.6206	73.1407
246	Ghauri Town Phase 7	Ghauri Town	Islamabad	33.6185	73.1536
247	Gulberg Residencia	Islamabad Expressway	Islamabad	33.6002	73.2119
248	Korang Town	Islamabad Expressway	Islamabad	33.5774	73.1387
249	Pakistan Town	Islamabad Expressway	Islamabad	33.5752	73.1438
250	Police Foundation	Islamabad Expressway	Islamabad	33.5672	73.1325
251	Doctors Housing Society	Islamabad Expressway	Islamabad	33.5688	73.128
252	CBR Town	Islamabad Expressway	Islamabad	33.5573	73.1424
253	AGOCHS	Islamabad Expressway	Islamabad	33.5578	73.1476
254	Soan Garden	Islamabad Expressway	Islamabad	33.5625	73.1535
255	Jinnah Garden	Islamabad Expressway	Islamabad	33.568	73.1749
256	River Garden	Islamabad Expressway	Islamabad	33.5496	73.1686
257	Naval Anchorage	Japan Road	Islamabad	33.5696	73.1959
258	Zaraj	G.T. Road	Islamabad	33.5181	73.1575
259	Model Town Humak	Kahuta Road	Islamabad	33.5385	73.1404
260	DHA Phase 1	G.T. Road	Islamabad	33.5414	73.0974
261	DHA Phase 3	G.T. Road	Islamabad	33.4841	73.1838
262	DHA Phase 4	Adiala Road	Islamabad	33.5184	73.0765
263	DHA Phase 5	Islamabad Expressway	Islamabad	33.5346	73.1951
264	DHA Valley	Kahuta Road	Islamabad	33.4898	73.289
265	Rawat	G.T. Road	Islamabad	33.4968	73.1944
266	Bahria Town Phase 4	Bahria Town	Rawalpindi	33.543	73.1216
267	Bahria Town Phase 7	Bahria Town	Rawalpindi	33.5308	73.118
268	Bahria Town Phase 8	Bahria Town	Rawalpindi	33.5013	73.0873
269	Saddar	Rawalpindi Cantt	Rawalpindi	33.5954	73.0512
270	Raja Bazaar	Old City	Rawalpindi	33.6123	73.0563
271	Commercial Market	Satellite Town	Rawalpindi	33.6375	73.0708
272	Committee Chowk	Murree Road	Rawalpindi	33.6139	73.0652
273	6th Road	Satellite Town	Rawalpindi	33.6419	73.0768
274	Rawalpindi Railway Station	Saddar	Rawalpindi	33.6053	73.0455
275	Pir Wadhai Bus Terminal	Pir Wadhai	Rawalpindi	33.6322	73.0394
276	Rawalpindi Cricket Stadium	Murree Road	Rawalpindi	33.6515	73.0759
277	Ayub National Park	Morgah	Rawalpindi	33.5706	73.0857
278	Chaklala Scheme 3	Chaklala	Rawalpindi	33.5879	73.0872
279	Askari 1	Chaklala	Rawalpindi	33.5817	73.0879
280	Askari 2	Chaklala	Rawalpindi	33.5847	73.0834
281	Askari 3	Chaklala	Rawalpindi	33.5873	73.0816
282	Askari 4	Chaklala	Rawalpindi	33.5839	73.0803
283	Askari 5	Chaklala	Rawalpindi	33.5841	73.0865
284	Askari 6	Chaklala	Rawalpindi	33.5985	73.0948
285	Askari 7	Adiala Road	Rawalpindi	33.5604	73.0632
286	Askari 8	Chaklala	Rawalpindi	33.6055	73.0958
287	Askari 9	Chaklala	Rawalpindi	33.6053	73.0978
288	Askari 10	Chaklala	Rawalpindi	33.5869	73.0771
289	Askari 11	Range Road	Rawalpindi	33.599	73.0271
290	Askari 12	Chaklala	Rawalpindi	33.5982	73.0821
291	Askari 13	Adiala Road	Rawalpindi	33.5675	73.0627
292	Askari 14	Adiala Road	Rawalpindi	33.5421	73.067
293	Chaklala Scheme 1	Chaklala	Rawalpindi	33.5964	73.077
294	Chaklala Scheme 2	Chaklala	Rawalpindi	33.6047	73.0811
295	Chaklala Cantt	Chaklala	Rawalpindi	33.5956	73.0861
296	Bahria Town Phase 1	Bahria Town	Rawalpindi	33.5701	73.1163
297	Bahria Town Phase 2	Bahria Town	Rawalpindi	33.56	73.1195
298	Bahria Town Phase 3	Bahria Town	Rawalpindi	33.5511	73.1143
299	Bahria Town Phase 5	Bahria Town	Rawalpindi	33.5553	73.1308
300	Bahria Town Phase 6	Bahria Town	Rawalpindi	33.5558	73.1374
301	Bahria Overseas Enclave	Bahria Town	Rawalpindi	33.5077	73.0805
302	Bahria Garden City	Bahria Town	Rawalpindi	33.5188	73.119
303	Bahria Intellectual Village	Bahria Town	Rawalpindi	33.5266	73.0932
304	Safari Villas	Bahria Town	Rawalpindi	33.5731	73.1088
305	Safari Valley	Bahria Town	Rawalpindi	33.494	73.095
306	Airport Housing Society	Old Airport Road	Rawalpindi	33.5941	73.1307
307	Airport Housing Society Sector 1	Airport Housing Society	Rawalpindi	33.5965	73.1308
308	Airport Housing Society Sector 2	Airport Housing Society	Rawalpindi	33.5886	73.1353
309	Airport Housing Society Sector 3	Airport Housing Society	Rawalpindi	33.587	73.1311
310	Airport Housing Society Sector 4	Airport Housing Society	Rawalpindi	33.5843	73.1217
311	Gulraiz	High Court Road	Rawalpindi	33.5618	73.1054
312	Gulraiz Phase 2	Gulraiz	Rawalpindi	33.5597	73.1075
313	Gulraiz Phase 3	Gulraiz	Rawalpindi	33.5661	73.1058
314	Gulraiz Phase 4	Gulraiz	Rawalpindi	33.5649	73.1109
315	Gulraiz Phase 5	Gulraiz	Rawalpindi	33.5698	73.11
316	Gulraiz Phase 6	Gulraiz	Rawalpindi	33.572	73.108
317	Media Town	Islamabad Expressway	Rawalpindi	33.5628	73.1264
318	Gulbahar Scheme	Old Airport Road	Rawalpindi	33.5889	73.1268
319	Judicial Colony	Old Airport Road	Rawalpindi	33.5955	73.1325
320	Gulzar-e-Quaid	Old Airport Road	Rawalpindi	33.5989	73.13
321	Wakeel Colony	Old Airport Road	Rawalpindi	33.5922	73.1197
322	Shah Khalid Colony	Old Airport Road	Rawalpindi	33.604	73.114
323	Rahimabad	Old Airport Road	Rawalpindi	33.6018	73.083
324	Fazal Town Phase 1	Old Airport Road	Rawalpindi	33.6034	73.1181
325	Fazal Town Phase 2	Old Airport Road	Rawalpindi	33.6056	73.1095
326	Shaheen Town	Old Airport Road	Rawalpindi	33.6103	73.1222
327	Dhoke Gangal	Old Airport Road	Rawalpindi	33.614	73.1141
328	Fazaia Colony	Islamabad Expressway	Rawalpindi	33.6194	73.1165
329	Gulistan Colony	Rawalpindi Cantt	Rawalpindi	33.5707	73.092
330	Morgah	G.T. Road	Rawalpindi	33.5475	73.085
331	Civil Lines	Rawalpindi Cantt	Rawalpindi	33.5904	73.066
332	Kutchery Chowk	Rawalpindi Cantt	Rawalpindi	33.584	73.067
333	Jinnah Park	Rawalpindi Cantt	Rawalpindi	33.585	73.074
334	Jhanda Chichi	Rawalpindi Cantt	Rawalpindi	33.5905	73.0742
335	Lalkurti	Rawalpindi Cantt	Rawalpindi	33.582	73.0559
336	Tench Bhatta	Rawalpindi Cantt	Rawalpindi	33.5809	73.0392
337	Lalazar	Rawalpindi Cantt	Rawalpindi	33.5709	73.0607
338	New Lalazar	Adiala Road	Rawalpindi	33.5589	73.0678
339	Dheri Hassanabad	Rawalpindi Cantt	Rawalpindi	33.5737	73.0542
340	Qasim Market	Rawalpindi Cantt	Rawalpindi	33.6	73.034
341	Tulsa Road	Rawalpindi Cantt	Rawalpindi	33.563	73.043
342	Sher Zaman Colony	Rawalpindi Cantt	Rawalpindi	33.5623	73.0449
343	Dhoke Syedan	Rawalpindi Cantt	Rawalpindi	33.5814	73.0199
344	Range Road	Rawalpindi Cantt	Rawalpindi	33.5986	73.018
345	Afshan Colony	Range Road	Rawalpindi	33.595	73.0253
346	Shalley Valley	Range Road	Rawalpindi	33.5964	73.0127
347	Misryal Road	Peshawar Road	Rawalpindi	33.6005	72.998
348	Chur Harpal	Peshawar Road	Rawalpindi	33.6062	73.0031
349	PIA Colony	Peshawar Road	Rawalpindi	33.602	73.007
350	Westridge 1	Peshawar Road	Rawalpindi	33.6112	73.0154
351	Westridge 2	Peshawar Road	Rawalpindi	33.6176	73.0277
352	Westridge 3	Peshawar Road	Rawalpindi	33.6194	73.02
353	Dhamial	Dhamial Road	Rawalpindi	33.5506	73.0197
354	Pir Mehr Ali Shah Town	Chakri Road	Rawalpindi	33.5468	72.9992
355	Adiala Road	Adiala Road	Rawalpindi	33.5509	73.0562
356	Gulshan Abad	Adiala Road	Rawalpindi	33.5313	73.0607
357	Samarzar	Adiala Road	Rawalpindi	33.5277	73.0445
358	Snober City	Adiala Road	Rawalpindi	33.5204	73.0522
359	PGSHF	Adiala Road	Rawalpindi	33.5175	73.0466
360	Khayaban-e-Sir Syed	Pir Wadhai	Rawalpindi	33.6399	73.0487
361	Dhoke Hassu	Pir Wadhai	Rawalpindi	33.6254	73.0351
362	New Katarian	Satellite Town	Rawalpindi	33.6455	73.0561
363	Pindora	Satellite Town	Rawalpindi	33.6497	73.0689
364	Satellite Town	Satellite Town	Rawalpindi	33.6384	73.0697
365	Chandni Chowk	Satellite Town	Rawalpindi	33.631	73.073
366	Asghar Mall	Satellite Town	Rawalpindi	33.6311	73.0637
367	Afandi Colony	Satellite Town	Rawalpindi	33.6307	73.077
368	Shamsabad	Murree Road	Rawalpindi	33.6517	73.0815
369	Dhoke Kala Khan	Shamsabad	Rawalpindi	33.6528	73.0913
370	Dhoke Kashmirian	Murree Road	Rawalpindi	33.644	73.0892
371	Sadiqabad	Sadiqabad	Rawalpindi	33.6343	73.0845
372	Muslim Town	Sadiqabad	Rawalpindi	33.6312	73.0929
373	Khurram Colony	Sadiqabad	Rawalpindi	33.6251	73.0924
374	Chah Sultan	Murree Road	Rawalpindi	33.6245	73.0724
375	Waris Khan	Murree Road	Rawalpindi	33.6197	73.0672
376	Dhoke Khabba	Committee Chowk	Rawalpindi	33.613	73.0728
377	Arya Mohalla	Committee Chowk	Rawalpindi	33.6055	73.0678
378	Liaquat Bagh	Murree Road	Rawalpindi	33.606	73.064
379	Marir Chowk	Murree Road	Rawalpindi	33.5993	73.0621
380	Banni	Old City	Rawalpindi	33.6241	73.0602
381	Dhoke Ratta	Old City	Rawalpindi	33.614	73.044
382	Gawalmandi	Old City	Rawalpindi	33.6062	73.0572
383	Holy Family Hospital	Satellite Town	Rawalpindi	33.641	73.057
384	Benazir Bhutto Hospital	Murree Road	Rawalpindi	33.628	73.072
385	DHQ Hospital	Raja Bazaar	Rawalpindi	33.613	73.053
386	CMH Rawalpindi	Rawalpindi Cantt	Rawalpindi	33.582	73.049
387	Military Hospital	Rawalpindi Cantt	Rawalpindi	33.596	73.044
388	Fauji Foundation Hospital	G.T. Road	Rawalpindi	33.552	73.095
389	Rawalpindi Institute of Cardiology	Rawal Road	Rawalpindi	33.616	73.081
390	Arid Agriculture University	Murree Road	Rawalpindi	33.648	73.083
391	Fatima Jinnah Women University	Rawalpindi Cantt	Rawalpindi	33.588	73.064
392	Silver City	Girja Road	Rawalpindi	33.5469	72.9456
393	Taj Residencia	Srinagar Highway	Rawalpindi	33.59	72.9628
394	Al-Haram City	Chakri Road	Rawalpindi	33.5026	72.959
395	Capital Smart City	Chakri Road	Rawalpindi	33.4604	72.868
\.


--
-- Data for Name: offers; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.offers (id, driver_id, pickup_id, dropoff_id, pickup_at, withdrawn_at, created_at) FROM stdin;
1	28	254	165	2027-01-01 08:00:00+05	\N	2026-12-31 21:11:32.57893+05
2	29	207	201	2027-01-01 09:00:00+05	\N	2026-12-31 21:11:32.57893+05
3	26	85	165	2027-01-01 08:30:00+05	\N	2026-12-31 21:11:32.57893+05
4	31	80	166	2027-01-01 08:00:00+05	\N	2026-12-31 21:11:32.57893+05
5	30	267	162	2027-01-01 08:00:00+05	\N	2026-12-31 21:11:32.57893+05
6	32	165	254	2027-01-01 17:00:00+05	\N	2026-12-31 21:11:32.57893+05
7	27	165	85	2027-01-01 17:00:00+05	\N	2026-12-31 21:11:32.57893+05
8	28	254	165	2027-01-02 08:00:00+05	\N	2026-12-31 21:11:32.57893+05
9	29	44	167	2027-01-02 08:30:00+05	\N	2026-12-31 21:11:32.57893+05
\.


--
-- Data for Name: password_resets; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.password_resets (id, user_id, code_hash, tries, created_at, expires_at) FROM stdin;
\.


--
-- Data for Name: ratings; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ratings (ride_id, rated_by, rated_user, stars, comment, created_at) FROM stdin;
200	5	32	5	Very polite	2026-12-30 19:59:21.428+05
200	32	5	5	\N	2026-12-30 20:13:21.428+05
199	34	2	4	\N	2026-12-30 16:55:17.142+05
197	32	11	5	\N	2026-12-29 20:15:42.857+05
198	33	14	5	\N	2026-12-29 17:01:00+05
196	2	30	5	\N	2026-12-29 11:59:55.714+05
196	30	2	5	\N	2026-12-29 11:41:55.714+05
193	3	34	5	Very polite	2026-12-28 09:04:00+05
193	34	3	5	\N	2026-12-28 09:27:00+05
190	20	30	4	Very polite	2026-12-27 19:27:47.142+05
190	30	20	5	\N	2026-12-27 19:31:47.142+05
192	9	33	5	Knew a faster way	2026-12-27 18:37:51.428+05
192	33	9	5	\N	2026-12-27 18:46:51.428+05
189	10	32	5	\N	2026-12-27 09:42:17.142+05
191	19	35	5	Clean car, safe driving	2026-12-27 09:06:00+05
191	35	19	5	\N	2026-12-27 10:20:00+05
187	32	1	4	\N	2026-12-26 13:32:42.857+05
186	28	2	5	\N	2026-12-26 08:17:55.714+05
181	3	27	5	\N	2026-12-24 08:57:21.428+05
180	15	35	5	Clean car, safe driving	2026-12-23 23:40:00+05
179	1	32	5	\N	2026-12-23 16:28:17.142+05
178	13	34	5	\N	2026-12-23 10:45:42.857+05
178	34	13	4	\N	2026-12-23 11:00:42.857+05
177	2	27	5	\N	2026-12-23 09:52:00+05
177	27	2	5	\N	2026-12-23 10:18:00+05
176	12	35	5	Clean car, safe driving	2026-12-23 09:43:25.714+05
176	35	12	5	\N	2026-12-23 08:57:25.714+05
173	26	3	5	\N	2026-12-22 22:35:17.142+05
175	1	27	3	\N	2026-12-22 17:30:38.571+05
175	27	1	5	\N	2026-12-22 17:12:38.571+05
172	31	25	5	\N	2026-12-22 18:12:55.714+05
174	17	30	5	\N	2026-12-22 18:08:51.428+05
174	30	17	5	\N	2026-12-22 18:11:51.428+05
171	2	31	5	\N	2026-12-22 09:14:00+05
171	31	2	5	\N	2026-12-22 08:54:00+05
169	21	33	5	\N	2026-12-21 18:08:55.714+05
169	33	21	5	\N	2026-12-21 17:17:55.714+05
168	1	33	5	Very polite	2026-12-21 10:48:47.142+05
168	33	1	4	\N	2026-12-21 11:59:47.142+05
166	1	35	5	On time and friendly	2026-12-20 22:26:38.571+05
167	1	32	5	Very polite	2026-12-20 19:07:00+05
167	32	1	5	\N	2026-12-20 20:06:00+05
165	1	35	5	Very polite	2026-12-20 12:34:00+05
165	35	1	5	Very polite	2026-12-20 11:30:00+05
163	9	35	5	\N	2026-12-19 20:01:08.571+05
163	35	9	5	\N	2026-12-19 20:15:08.571+05
164	6	32	3	\N	2026-12-19 16:48:12.857+05
164	32	6	3	\N	2026-12-19 17:13:12.857+05
161	13	31	5	\N	2026-12-19 17:02:38.571+05
161	31	13	5	\N	2026-12-19 16:21:38.571+05
162	32	2	5	\N	2026-12-19 12:01:04.285+05
160	22	35	5	Clean car, safe driving	2026-12-19 11:01:34.285+05
160	35	22	5	Paid the exact amount	2026-12-19 10:27:34.285+05
157	14	27	3	Was on the phone while driving	2026-12-18 12:40:00+05
158	6	28	5	\N	2026-12-18 12:09:51.428+05
158	28	6	4	\N	2026-12-18 11:57:51.428+05
155	24	30	3	\N	2026-12-17 22:52:21.428+05
155	30	24	3	I had to wait 10 minutes	2026-12-17 22:08:21.428+05
152	13	29	5	Knew a faster way	2026-12-17 12:30:21.428+05
152	29	13	5	Very polite	2026-12-17 12:46:21.428+05
153	4	28	5	\N	2026-12-17 09:19:12.857+05
153	28	4	5	Was ready on time	2026-12-17 08:48:12.857+05
150	19	30	5	Clean car, safe driving	2026-12-16 18:40:55.714+05
150	30	19	5	\N	2026-12-16 18:16:55.714+05
151	23	26	5	\N	2026-12-16 16:25:08.571+05
151	26	23	4	\N	2026-12-16 16:55:08.571+05
148	15	31	5	\N	2026-12-16 12:36:55.714+05
147	2	31	4	\N	2026-12-15 12:29:30+05
147	31	2	3	\N	2026-12-15 12:26:30+05
146	1	34	5	\N	2026-12-15 11:25:00+05
146	34	1	5	\N	2026-12-15 11:48:00+05
145	2	30	3	Came 10 minutes late	2026-12-14 08:53:00+05
145	30	2	5	\N	2026-12-14 09:22:00+05
143	10	33	5	Knew a faster way	2026-12-13 21:39:55.714+05
143	33	10	4	\N	2026-12-13 22:06:55.714+05
144	1	30	2	Came 10 minutes late	2026-12-13 17:08:25.714+05
144	30	1	5	\N	2026-12-13 17:14:25.714+05
139	25	31	3	\N	2026-12-12 11:34:25.714+05
139	31	25	3	\N	2026-12-12 11:40:25.714+05
138	16	30	3	Was on the phone while driving	2026-12-12 10:50:55.714+05
136	2	33	5	\N	2026-12-11 12:28:21.428+05
136	33	2	5	\N	2026-12-11 12:11:21.428+05
134	21	32	4	Clean car, safe driving	2026-12-10 21:34:25.714+05
134	32	21	5	\N	2026-12-10 21:58:25.714+05
133	1	29	5	\N	2026-12-10 20:00:21.428+05
133	29	1	5	Paid the exact amount	2026-12-10 21:04:21.428+05
131	35	6	5	\N	2026-12-10 11:34:47.142+05
132	1	32	5	\N	2026-12-10 08:55:00+05
132	32	1	5	\N	2026-12-10 08:36:00+05
130	30	13	4	\N	2026-12-09 22:05:08.571+05
129	25	34	5	Clean car, safe driving	2026-12-09 09:28:42.857+05
129	34	25	4	\N	2026-12-09 08:59:42.857+05
127	5	33	5	On time and friendly	2026-12-08 23:16:42.857+05
127	33	5	5	\N	2026-12-08 23:47:42.857+05
126	9	26	3	\N	2026-12-08 10:09:21.428+05
126	26	9	5	\N	2026-12-08 09:51:21.428+05
123	7	32	5	On time and friendly	2026-12-07 16:55:30+05
120	30	24	5	\N	2026-12-07 12:55:47.142+05
119	2	35	5	\N	2026-12-06 11:01:38.571+05
119	35	2	3	I had to wait 10 minutes	2026-12-06 10:30:38.571+05
116	10	32	5	Very polite	2026-12-05 11:11:04.285+05
116	32	10	5	\N	2026-12-05 11:37:04.285+05
115	19	34	2	\N	2026-12-05 11:23:38.571+05
114	5	33	5	\N	2026-12-05 09:31:42.857+05
118	30	16	5	\N	2026-12-05 09:52:12.857+05
110	16	28	5	Helped with my bags	2026-12-04 12:09:51.428+05
111	11	28	4	On time and friendly	2026-12-04 09:35:21.428+05
111	28	11	5	\N	2026-12-04 08:56:21.428+05
112	33	16	5	\N	2026-12-04 08:52:12.857+05
109	28	2	5	\N	2026-12-03 18:36:17.142+05
108	29	22	5	\N	2026-12-03 12:26:04.285+05
106	5	30	4	\N	2026-12-03 11:33:00+05
107	1	35	5	\N	2026-12-03 12:32:34.285+05
107	35	1	5	Very polite	2026-12-03 13:27:34.285+05
105	34	2	5	\N	2026-12-02 22:19:12.857+05
104	30	22	2	\N	2026-12-02 12:56:04.285+05
103	14	34	4	\N	2026-12-02 10:46:00+05
103	34	14	5	\N	2026-12-02 10:47:00+05
98	24	29	5	\N	2026-11-30 09:43:25.714+05
98	29	24	5	\N	2026-11-30 08:19:25.714+05
99	4	29	5	\N	2026-11-29 22:40:38.571+05
99	29	4	5	\N	2026-11-29 22:40:38.571+05
97	3	33	3	Was on the phone while driving	2026-11-29 22:16:42.857+05
96	11	35	5	\N	2026-11-29 12:00:55.714+05
96	35	11	4	\N	2026-11-29 12:50:55.714+05
94	29	23	5	\N	2026-11-29 11:51:55.714+05
95	12	28	5	Helped with my bags	2026-11-29 10:19:51.428+05
95	28	12	4	\N	2026-11-29 10:55:51.428+05
93	22	35	5	Clean car, safe driving	2026-11-28 19:33:38.571+05
93	35	22	5	\N	2026-11-28 18:51:38.571+05
92	33	10	2	\N	2026-11-28 10:15:30+05
90	19	26	5	\N	2026-11-28 10:10:04.285+05
91	2	28	5	\N	2026-11-28 09:35:21.428+05
88	3	30	5	\N	2026-11-27 18:45:04.285+05
88	30	3	5	\N	2026-11-27 19:46:04.285+05
89	1	35	5	\N	2026-11-27 17:00:00+05
89	35	1	5	\N	2026-11-27 17:23:00+05
86	9	34	5	Knew a faster way	2026-11-27 10:43:04.285+05
86	34	9	2	\N	2026-11-27 10:38:04.285+05
87	35	16	4	\N	2026-11-27 10:30:38.571+05
85	17	26	2	Drove too fast	2026-11-26 21:10:21.428+05
83	25	31	3	\N	2026-11-26 18:38:38.571+05
83	31	25	4	\N	2026-11-26 18:14:38.571+05
84	32	6	4	\N	2026-11-26 12:22:55.714+05
81	15	26	5	\N	2026-11-26 13:16:21.428+05
81	26	15	3	\N	2026-11-26 12:18:21.428+05
80	2	26	3	Came 10 minutes late	2026-11-26 09:16:00+05
78	25	29	5	\N	2026-11-25 12:09:00+05
78	29	25	4	\N	2026-11-25 13:03:00+05
76	11	34	5	\N	2026-11-24 21:58:38.571+05
76	34	11	5	Paid the exact amount	2026-11-24 22:10:38.571+05
75	1	26	5	Clean car, safe driving	2026-11-24 09:15:38.571+05
75	26	1	5	\N	2026-11-24 08:43:38.571+05
73	19	32	5	Clean car, safe driving	2026-11-22 11:38:21.428+05
73	32	19	5	Very polite	2026-11-22 11:24:21.428+05
72	1	35	4	Very polite	2026-11-21 20:51:55.714+05
72	35	1	5	\N	2026-11-21 20:54:55.714+05
71	5	30	3	Drove too fast	2026-11-21 11:46:00+05
71	30	5	5	\N	2026-11-21 11:47:00+05
70	4	34	5	Helped with my bags	2026-11-21 08:40:00+05
70	34	4	5	\N	2026-11-21 07:42:00+05
69	2	27	5	\N	2026-11-20 22:04:00+05
69	27	2	4	Very polite	2026-11-20 23:22:00+05
68	10	26	5	Clean car, safe driving	2026-11-20 18:34:25.714+05
68	26	10	5	Paid the exact amount	2026-11-20 18:22:25.714+05
67	3	29	5	Helped with my bags	2026-11-20 09:40:47.142+05
67	29	3	5	\N	2026-11-20 09:49:47.142+05
66	32	15	5	\N	2026-11-19 19:56:17.142+05
64	9	32	5	\N	2026-11-19 15:53:12.857+05
64	32	9	4	\N	2026-11-19 16:13:12.857+05
65	2	34	5	Knew a faster way	2026-11-19 11:37:38.571+05
62	21	31	5	Very polite	2026-11-18 20:10:00+05
61	5	33	5	\N	2026-11-18 17:55:08.571+05
61	33	5	5	Paid the exact amount	2026-11-18 17:00:08.571+05
59	7	28	5	\N	2026-11-18 12:46:17.142+05
59	28	7	5	\N	2026-11-18 12:51:17.142+05
60	1	34	5	\N	2026-11-18 10:33:00+05
60	34	1	5	\N	2026-11-18 10:54:00+05
57	32	9	5	\N	2026-11-17 10:37:21.428+05
58	1	30	5	\N	2026-11-17 10:34:21.428+05
58	30	1	3	\N	2026-11-17 09:31:21.428+05
54	1	28	5	\N	2026-11-16 12:20:21.428+05
54	28	1	2	\N	2026-11-16 12:21:21.428+05
55	26	7	5	\N	2026-11-16 11:38:42.857+05
53	30	8	3	The pickup point was hard to find	2026-11-16 12:31:21.428+05
52	10	28	5	\N	2026-11-15 20:27:38.571+05
52	28	10	2	I had to wait 10 minutes	2026-11-15 21:09:38.571+05
51	2	33	5	\N	2026-11-15 13:17:55.714+05
51	33	2	5	\N	2026-11-15 13:28:55.714+05
50	25	33	5	\N	2026-11-15 09:08:12.857+05
50	33	25	5	\N	2026-11-15 10:05:12.857+05
46	17	30	2	Came 10 minutes late	2026-11-13 21:29:12.857+05
44	1	33	5	Clean car, safe driving	2026-11-13 20:34:51.428+05
44	33	1	3	\N	2026-11-13 20:15:51.428+05
48	1	33	5	\N	2026-11-13 13:38:00+05
45	26	4	5	Paid the exact amount	2026-11-13 11:10:38.571+05
47	8	30	5	On time and friendly	2026-11-13 10:44:17.142+05
47	30	8	5	\N	2026-11-13 09:39:17.142+05
42	2	27	5	Helped with my bags	2026-11-13 07:48:38.571+05
42	27	2	5	\N	2026-11-13 07:37:38.571+05
41	21	35	5	\N	2026-11-12 22:54:00+05
41	35	21	5	\N	2026-11-12 23:03:00+05
39	8	28	5	Helped with my bags	2026-11-11 20:55:21.428+05
39	28	8	4	\N	2026-11-11 20:57:21.428+05
37	7	31	5	Knew a faster way	2026-11-11 12:34:51.428+05
37	31	7	4	Paid the exact amount	2026-11-11 12:22:51.428+05
38	33	24	5	Very polite	2026-11-11 11:58:17.142+05
36	22	31	5	Helped with my bags	2026-11-10 22:15:55.714+05
36	31	22	5	\N	2026-11-10 22:08:55.714+05
35	2	30	4	\N	2026-11-10 21:37:30+05
35	30	2	5	\N	2026-11-10 21:15:30+05
32	1	26	5	\N	2026-11-10 12:40:34.285+05
32	26	1	4	\N	2026-11-10 12:19:34.285+05
33	15	34	5	\N	2026-11-10 11:45:08.571+05
30	30	21	5	\N	2026-11-09 23:24:17.142+05
29	20	35	5	\N	2026-11-09 23:09:21.428+05
28	24	30	5	\N	2026-11-09 12:57:38.571+05
27	18	35	4	Helped with my bags	2026-11-09 11:04:34.285+05
27	35	18	4	\N	2026-11-09 11:30:34.285+05
26	35	5	5	\N	2026-11-08 19:22:51.428+05
24	24	30	5	Helped with my bags	2026-11-08 12:53:25.714+05
24	30	24	4	\N	2026-11-08 12:52:25.714+05
22	33	12	3	\N	2026-11-07 20:54:30+05
21	10	27	5	\N	2026-11-07 10:58:51.428+05
21	27	10	5	\N	2026-11-07 12:15:51.428+05
19	17	30	4	\N	2026-11-07 09:59:51.428+05
19	30	17	5	Very polite	2026-11-07 10:04:51.428+05
20	28	5	5	\N	2026-11-07 09:59:21.428+05
14	19	30	5	Very polite	2026-11-06 18:48:00+05
14	30	19	5	\N	2026-11-06 18:37:00+05
17	8	33	5	Very polite	2026-11-06 17:01:38.571+05
15	10	33	5	\N	2026-11-06 08:17:38.571+05
15	33	10	5	Was ready on time	2026-11-06 09:28:38.571+05
12	21	32	4	Helped with my bags	2026-11-05 11:27:08.571+05
12	32	21	5	\N	2026-11-05 11:19:08.571+05
11	28	17	4	\N	2026-11-04 18:56:38.571+05
9	6	28	5	\N	2026-11-04 09:04:08.571+05
9	28	6	5	\N	2026-11-04 09:05:08.571+05
8	33	9	5	\N	2026-11-03 23:22:51.428+05
7	14	27	4	Knew a faster way	2026-11-03 11:27:17.142+05
7	27	14	3	I had to wait 10 minutes	2026-11-03 11:50:17.142+05
6	17	26	3	\N	2026-11-03 09:50:34.285+05
6	26	17	5	\N	2026-11-03 10:00:34.285+05
4	22	28	3	\N	2026-11-03 10:01:34.285+05
4	28	22	5	\N	2026-11-03 10:23:34.285+05
2	6	30	4	Knew a faster way	2026-11-02 23:20:17.142+05
2	30	6	5	Paid the exact amount	2026-11-02 22:11:17.142+05
\.


--
-- Data for Name: ride_events; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ride_events (id, ride_id, from_status, to_status, changed_by, created_at) FROM stdin;
1	1	\N	requested	15	2026-11-01 03:56:00+05
2	1	requested	cancelled	15	2026-11-01 14:01:15.173+05
3	2	\N	requested	6	2026-11-02 12:34:00+05
4	2	requested	accepted	30	2026-11-02 14:28:55.552+05
5	2	accepted	started	30	2026-11-02 20:58:00+05
6	2	started	completed	30	2026-11-02 21:56:17.142+05
7	3	\N	requested	11	2026-11-02 18:15:00+05
8	3	requested	cancelled	\N	2026-11-02 22:10:00+05
9	4	\N	requested	22	2026-11-03 00:38:00+05
10	4	requested	accepted	28	2026-11-03 04:03:23.014+05
11	4	accepted	started	28	2026-11-03 08:23:00+05
12	4	started	completed	28	2026-11-03 09:33:34.285+05
13	5	\N	requested	1	2026-11-03 02:47:00+05
14	5	requested	cancelled	\N	2026-11-03 16:35:00+05
15	6	\N	requested	17	2026-11-03 03:03:00+05
16	6	requested	accepted	26	2026-11-03 05:01:59.525+05
17	6	accepted	started	26	2026-11-03 08:47:00+05
18	6	started	completed	26	2026-11-03 09:42:34.285+05
19	7	\N	requested	14	2026-11-03 07:51:00+05
20	7	requested	accepted	27	2026-11-03 08:30:32.068+05
21	7	accepted	started	27	2026-11-03 09:50:00+05
22	7	started	completed	27	2026-11-03 10:22:17.142+05
23	8	\N	requested	9	2026-11-03 10:29:00+05
24	8	requested	accepted	33	2026-11-03 12:43:30.29+05
25	8	accepted	started	33	2026-11-03 21:28:00+05
26	8	started	completed	33	2026-11-03 22:23:51.428+05
27	9	\N	requested	6	2026-11-03 20:17:00+05
28	9	requested	accepted	28	2026-11-03 23:10:54.523+05
29	9	accepted	started	28	2026-11-04 07:08:00+05
30	9	started	completed	28	2026-11-04 07:37:08.571+05
31	10	\N	requested	10	2026-11-04 06:48:00+05
32	10	requested	cancelled	\N	2026-11-04 11:55:00+05
33	11	\N	requested	17	2026-11-04 16:41:00+05
34	11	requested	accepted	28	2026-11-04 17:00:28.059+05
35	11	accepted	started	28	2026-11-04 17:48:00+05
36	11	started	completed	28	2026-11-04 18:43:38.571+05
37	12	\N	requested	21	2026-11-05 01:29:00+05
38	12	requested	accepted	32	2026-11-05 01:59:33.954+05
39	12	accepted	started	32	2026-11-05 10:27:00+05
40	12	started	completed	32	2026-11-05 11:07:08.571+05
41	13	\N	requested	5	2026-11-05 02:11:00+05
42	13	requested	cancelled	5	2026-11-05 04:35:51.847+05
43	14	\N	requested	19	2026-11-06 06:38:00+05
44	14	requested	accepted	30	2026-11-06 10:56:06.557+05
45	14	accepted	started	30	2026-11-06 17:13:00+05
46	14	started	completed	30	2026-11-06 17:40:00+05
47	15	\N	requested	10	2026-11-06 06:53:00+05
48	15	requested	accepted	33	2026-11-06 06:55:09.163+05
49	15	accepted	started	33	2026-11-06 07:22:00+05
50	15	started	completed	33	2026-11-06 07:59:38.571+05
51	16	\N	requested	12	2026-11-06 07:29:00+05
52	16	requested	accepted	26	2026-11-06 08:33:38.862+05
53	16	accepted	started	26	2026-11-06 10:16:00+05
54	16	started	completed	26	2026-11-06 11:12:51.428+05
55	17	\N	requested	8	2026-11-06 14:34:00+05
56	17	requested	accepted	33	2026-11-06 14:47:14.52+05
57	17	accepted	started	33	2026-11-06 16:05:00+05
58	17	started	completed	33	2026-11-06 16:42:38.571+05
59	18	\N	requested	21	2026-11-06 22:40:00+05
60	18	requested	cancelled	\N	2026-11-07 08:50:00+05
61	19	\N	requested	17	2026-11-07 01:09:00+05
62	19	requested	accepted	30	2026-11-07 01:38:24.633+05
63	19	accepted	started	30	2026-11-07 08:36:00+05
64	19	started	completed	30	2026-11-07 08:52:51.428+05
65	20	\N	requested	5	2026-11-07 05:03:00+05
66	20	requested	accepted	28	2026-11-07 05:55:58.725+05
67	20	accepted	started	28	2026-11-07 08:07:00+05
68	20	started	completed	28	2026-11-07 08:35:21.428+05
69	21	\N	requested	10	2026-11-07 05:13:00+05
70	21	requested	accepted	27	2026-11-07 06:49:38.803+05
71	21	accepted	started	27	2026-11-07 10:38:00+05
72	21	started	completed	27	2026-11-07 10:54:51.428+05
73	22	\N	requested	12	2026-11-07 10:48:00+05
74	22	requested	accepted	33	2026-11-07 12:02:02.95+05
75	22	accepted	started	33	2026-11-07 20:28:00+05
76	22	started	completed	33	2026-11-07 20:44:30+05
77	23	\N	requested	22	2026-11-07 18:26:00+05
78	23	requested	cancelled	22	2026-11-07 21:17:03.864+05
79	24	\N	requested	24	2026-11-08 04:21:00+05
80	24	requested	accepted	30	2026-11-08 06:02:07.071+05
81	24	accepted	started	30	2026-11-08 10:35:00+05
82	24	started	completed	30	2026-11-08 11:28:25.714+05
83	25	\N	requested	12	2026-11-08 07:03:00+05
84	25	requested	cancelled	\N	2026-11-08 09:20:00+05
85	26	\N	requested	5	2026-11-08 08:43:00+05
86	26	requested	accepted	35	2026-11-08 12:47:45.324+05
87	26	accepted	started	35	2026-11-08 17:56:00+05
88	26	started	completed	35	2026-11-08 18:24:51.428+05
89	27	\N	requested	18	2026-11-09 03:12:00+05
90	27	requested	accepted	35	2026-11-09 04:38:28.936+05
91	27	accepted	started	35	2026-11-09 09:34:00+05
92	27	started	completed	35	2026-11-09 10:28:34.285+05
93	28	\N	requested	24	2026-11-09 07:52:00+05
94	28	requested	accepted	30	2026-11-09 09:21:51.87+05
95	28	accepted	started	30	2026-11-09 11:49:00+05
96	28	started	completed	30	2026-11-09 12:56:38.571+05
97	29	\N	requested	20	2026-11-09 12:47:00+05
98	29	requested	accepted	35	2026-11-09 15:03:25.103+05
99	29	accepted	started	35	2026-11-09 21:30:00+05
100	29	started	completed	35	2026-11-09 22:12:21.428+05
101	30	\N	requested	21	2026-11-09 12:55:00+05
102	30	requested	accepted	30	2026-11-09 16:07:43.42+05
103	30	accepted	started	30	2026-11-09 21:52:00+05
104	30	started	completed	30	2026-11-09 22:49:17.142+05
105	31	\N	requested	14	2026-11-09 18:22:00+05
106	31	requested	cancelled	14	2026-11-09 18:31:19.609+05
107	32	\N	requested	1	2026-11-09 20:16:00+05
108	32	requested	accepted	26	2026-11-10 02:23:30.536+05
109	32	accepted	started	26	2026-11-10 10:45:00+05
110	32	started	completed	26	2026-11-10 11:46:34.285+05
111	33	\N	requested	15	2026-11-09 20:23:00+05
112	33	requested	accepted	34	2026-11-10 01:11:19.942+05
113	33	accepted	started	34	2026-11-10 10:24:00+05
114	33	started	completed	34	2026-11-10 10:55:08.571+05
115	34	\N	requested	19	2026-11-10 02:13:00+05
116	34	requested	cancelled	19	2026-11-10 05:12:03.964+05
117	35	\N	requested	2	2026-11-10 18:33:00+05
118	35	requested	accepted	30	2026-11-10 18:49:36.92+05
119	35	accepted	started	30	2026-11-10 19:18:00+05
120	35	started	completed	30	2026-11-10 20:33:30+05
121	36	\N	requested	22	2026-11-10 20:50:00+05
122	36	requested	accepted	31	2026-11-10 21:01:17.84+05
123	36	accepted	started	31	2026-11-10 21:31:00+05
124	36	started	completed	31	2026-11-10 21:48:55.714+05
125	37	\N	requested	7	2026-11-11 01:44:00+05
126	37	requested	accepted	31	2026-11-11 03:46:56.37+05
127	37	accepted	started	31	2026-11-11 11:40:00+05
128	37	started	completed	31	2026-11-11 11:57:51.428+05
129	38	\N	requested	24	2026-11-11 04:06:00+05
130	38	requested	accepted	33	2026-11-11 04:48:11.884+05
131	38	accepted	started	33	2026-11-11 08:44:00+05
132	38	started	completed	33	2026-11-11 10:43:17.142+05
133	39	\N	requested	8	2026-11-11 14:42:00+05
134	39	requested	accepted	28	2026-11-11 15:26:33.18+05
135	39	accepted	started	28	2026-11-11 19:32:00+05
136	39	started	completed	28	2026-11-11 20:07:21.428+05
137	40	\N	requested	21	2026-11-11 16:53:00+05
138	40	requested	cancelled	21	2026-11-11 17:42:23.599+05
139	41	\N	requested	21	2026-11-12 11:09:00+05
140	41	requested	accepted	35	2026-11-12 15:21:46.274+05
141	41	accepted	started	35	2026-11-12 21:04:00+05
142	41	started	completed	35	2026-11-12 21:50:00+05
143	42	\N	requested	2	2026-11-13 02:32:00+05
144	42	requested	accepted	27	2026-11-13 02:51:37.154+05
145	42	accepted	started	27	2026-11-13 07:05:00+05
146	42	started	completed	27	2026-11-13 07:21:38.571+05
147	43	\N	requested	5	2026-11-13 04:32:00+05
148	43	requested	cancelled	5	2026-11-13 09:18:34.38+05
149	44	\N	requested	1	2026-11-13 05:57:00+05
150	44	requested	accepted	33	2026-11-13 11:03:01.734+05
151	44	accepted	started	33	2026-11-13 18:44:00+05
152	44	started	completed	33	2026-11-13 19:32:51.428+05
153	45	\N	requested	4	2026-11-13 07:35:00+05
154	45	requested	accepted	26	2026-11-13 08:03:11.398+05
155	45	accepted	started	26	2026-11-13 09:30:00+05
156	45	started	completed	26	2026-11-13 10:08:38.571+05
157	46	\N	requested	17	2026-11-13 08:00:00+05
158	46	requested	accepted	30	2026-11-13 10:54:05.772+05
159	46	accepted	started	30	2026-11-13 20:35:00+05
160	46	started	completed	30	2026-11-13 20:41:12.857+05
161	47	\N	requested	8	2026-11-13 08:23:00+05
162	47	requested	accepted	30	2026-11-13 08:24:53.319+05
163	47	accepted	started	30	2026-11-13 08:53:00+05
164	47	started	completed	30	2026-11-13 09:14:17.142+05
165	48	\N	requested	1	2026-11-13 10:36:00+05
166	48	requested	accepted	33	2026-11-13 10:54:48.871+05
167	48	accepted	started	33	2026-11-13 11:49:00+05
168	48	started	completed	33	2026-11-13 12:51:00+05
169	49	\N	requested	20	2026-11-13 23:14:00+05
170	49	requested	cancelled	\N	2026-11-14 11:20:00+05
171	50	\N	requested	25	2026-11-15 06:54:00+05
172	50	requested	accepted	33	2026-11-15 06:59:38.696+05
173	50	accepted	started	33	2026-11-15 07:54:00+05
174	50	started	completed	33	2026-11-15 08:40:12.857+05
175	51	\N	requested	2	2026-11-15 08:29:00+05
176	51	requested	accepted	33	2026-11-15 09:13:51.414+05
177	51	accepted	started	33	2026-11-15 10:58:00+05
178	51	started	completed	33	2026-11-15 12:12:55.714+05
179	52	\N	requested	10	2026-11-15 16:10:00+05
180	52	requested	accepted	28	2026-11-15 17:44:47.874+05
181	52	accepted	started	28	2026-11-15 19:54:00+05
182	52	started	completed	28	2026-11-15 20:13:38.571+05
183	53	\N	requested	8	2026-11-15 20:15:00+05
184	53	requested	accepted	30	2026-11-15 23:52:42.577+05
185	53	accepted	started	30	2026-11-16 10:45:00+05
186	53	started	completed	30	2026-11-16 11:32:21.428+05
187	54	\N	requested	1	2026-11-15 21:50:00+05
188	54	requested	accepted	28	2026-11-16 04:02:03.225+05
189	54	accepted	started	28	2026-11-16 11:40:00+05
190	54	started	completed	28	2026-11-16 12:08:21.428+05
191	55	\N	requested	7	2026-11-15 22:31:00+05
192	55	requested	accepted	26	2026-11-16 01:19:09.397+05
193	55	accepted	started	26	2026-11-16 11:03:00+05
194	55	started	completed	26	2026-11-16 11:32:42.857+05
195	56	\N	requested	7	2026-11-16 15:57:00+05
196	56	requested	cancelled	7	2026-11-16 19:22:28.654+05
197	57	\N	requested	9	2026-11-16 20:07:00+05
198	57	requested	accepted	32	2026-11-17 01:14:17.955+05
199	57	accepted	started	32	2026-11-17 08:58:00+05
200	57	started	completed	32	2026-11-17 09:44:21.428+05
201	58	\N	requested	1	2026-11-17 07:03:00+05
202	58	requested	accepted	30	2026-11-17 07:08:29.846+05
203	58	accepted	started	30	2026-11-17 08:23:00+05
204	58	started	completed	30	2026-11-17 09:13:21.428+05
205	59	\N	requested	7	2026-11-17 20:15:00+05
206	59	requested	accepted	28	2026-11-17 23:27:12.198+05
207	59	accepted	started	28	2026-11-18 10:38:00+05
208	59	started	completed	28	2026-11-18 11:21:17.142+05
209	60	\N	requested	1	2026-11-17 21:47:00+05
210	60	requested	accepted	34	2026-11-18 02:06:07.62+05
211	60	accepted	started	34	2026-11-18 09:58:00+05
212	60	started	completed	34	2026-11-18 10:29:00+05
213	61	\N	requested	5	2026-11-18 07:25:00+05
214	61	requested	accepted	33	2026-11-18 09:15:20.935+05
215	61	accepted	started	33	2026-11-18 16:34:00+05
216	61	started	completed	33	2026-11-18 16:58:08.571+05
217	62	\N	requested	21	2026-11-18 12:27:00+05
218	62	requested	accepted	31	2026-11-18 13:20:47.462+05
219	62	accepted	started	31	2026-11-18 19:29:00+05
220	62	started	completed	31	2026-11-18 19:42:00+05
221	63	\N	requested	2	2026-11-18 18:05:00+05
222	63	requested	cancelled	2	2026-11-18 21:25:10.001+05
223	64	\N	requested	9	2026-11-19 03:41:00+05
224	64	requested	accepted	32	2026-11-19 07:12:26.774+05
225	64	accepted	started	32	2026-11-19 15:22:00+05
226	64	started	completed	32	2026-11-19 15:34:12.857+05
227	65	\N	requested	2	2026-11-19 05:04:00+05
228	65	requested	accepted	34	2026-11-19 06:54:00.585+05
229	65	accepted	started	34	2026-11-19 10:24:00+05
230	65	started	completed	34	2026-11-19 10:39:38.571+05
231	66	\N	requested	15	2026-11-19 17:41:00+05
232	66	requested	accepted	32	2026-11-19 17:51:20.054+05
233	66	accepted	started	32	2026-11-19 18:17:00+05
234	66	started	completed	32	2026-11-19 18:44:17.142+05
235	67	\N	requested	3	2026-11-20 00:39:00+05
236	67	requested	accepted	29	2026-11-20 02:09:18.759+05
237	67	accepted	started	29	2026-11-20 09:04:00+05
238	67	started	completed	29	2026-11-20 09:39:47.142+05
239	68	\N	requested	10	2026-11-20 10:01:00+05
240	68	requested	accepted	26	2026-11-20 10:31:17.724+05
241	68	accepted	started	26	2026-11-20 16:26:00+05
242	68	started	completed	26	2026-11-20 17:07:25.714+05
243	69	\N	requested	2	2026-11-20 10:36:00+05
244	69	requested	accepted	27	2026-11-20 11:37:45.903+05
245	69	accepted	started	27	2026-11-20 21:20:00+05
246	69	started	completed	27	2026-11-20 21:52:00+05
247	70	\N	requested	4	2026-11-20 16:11:00+05
248	70	requested	accepted	34	2026-11-20 19:18:32.043+05
249	70	accepted	started	34	2026-11-21 07:08:00+05
250	70	started	completed	34	2026-11-21 07:37:00+05
251	71	\N	requested	5	2026-11-20 23:22:00+05
252	71	requested	accepted	30	2026-11-21 01:23:15.576+05
253	71	accepted	started	30	2026-11-21 10:00:00+05
254	71	started	completed	30	2026-11-21 10:37:00+05
255	72	\N	requested	1	2026-11-21 15:57:00+05
256	72	requested	accepted	35	2026-11-21 17:17:24.772+05
257	72	accepted	started	35	2026-11-21 20:11:00+05
258	72	started	completed	35	2026-11-21 20:33:55.714+05
259	73	\N	requested	19	2026-11-22 00:46:00+05
260	73	requested	accepted	32	2026-11-22 04:37:31.11+05
261	73	accepted	started	32	2026-11-22 09:39:00+05
262	73	started	completed	32	2026-11-22 10:11:21.428+05
263	74	\N	requested	23	2026-11-23 02:36:00+05
264	74	requested	cancelled	23	2026-11-23 08:08:10.72+05
265	75	\N	requested	1	2026-11-24 04:42:00+05
266	75	requested	accepted	26	2026-11-24 06:01:36.807+05
267	75	accepted	started	26	2026-11-24 07:41:00+05
268	75	started	completed	26	2026-11-24 08:03:38.571+05
269	76	\N	requested	11	2026-11-24 08:21:00+05
270	76	requested	accepted	34	2026-11-24 09:24:54.427+05
271	76	accepted	started	34	2026-11-24 20:45:00+05
272	76	started	completed	34	2026-11-24 21:12:38.571+05
273	77	\N	requested	16	2026-11-24 23:49:00+05
274	77	requested	cancelled	16	2026-11-25 02:46:10.284+05
275	78	\N	requested	25	2026-11-25 03:21:00+05
276	78	requested	accepted	29	2026-11-25 04:48:52.21+05
277	78	accepted	started	29	2026-11-25 11:09:00+05
278	78	started	completed	29	2026-11-25 11:34:00+05
279	79	\N	requested	2	2026-11-25 05:57:00+05
280	79	requested	cancelled	\N	2026-11-25 10:30:00+05
281	80	\N	requested	2	2026-11-25 17:26:00+05
282	80	requested	accepted	26	2026-11-25 18:39:43.174+05
283	80	accepted	started	26	2026-11-26 07:22:00+05
284	80	started	completed	26	2026-11-26 08:08:00+05
285	81	\N	requested	15	2026-11-25 21:30:00+05
286	81	requested	accepted	26	2026-11-25 22:35:13.178+05
287	81	accepted	started	26	2026-11-26 10:41:00+05
288	81	started	completed	26	2026-11-26 11:48:21.428+05
289	82	\N	requested	14	2026-11-26 03:38:00+05
290	82	requested	cancelled	14	2026-11-26 09:43:30.441+05
291	83	\N	requested	25	2026-11-26 05:20:00+05
292	83	requested	accepted	31	2026-11-26 07:09:39.98+05
293	83	accepted	started	31	2026-11-26 16:59:00+05
294	83	started	completed	31	2026-11-26 17:21:38.571+05
295	84	\N	requested	6	2026-11-26 09:26:00+05
296	84	requested	accepted	32	2026-11-26 09:50:07.771+05
297	84	accepted	started	32	2026-11-26 11:11:00+05
298	84	started	completed	32	2026-11-26 12:02:55.714+05
299	85	\N	requested	17	2026-11-26 13:18:00+05
300	85	requested	accepted	26	2026-11-26 15:31:46.414+05
301	85	accepted	started	26	2026-11-26 19:47:00+05
302	85	started	completed	26	2026-11-26 21:06:21.428+05
303	86	\N	requested	9	2026-11-26 19:16:00+05
304	86	requested	accepted	34	2026-11-26 23:20:24.977+05
305	86	accepted	started	34	2026-11-27 09:35:00+05
306	86	started	completed	34	2026-11-27 10:09:04.285+05
307	87	\N	requested	16	2026-11-27 01:46:00+05
308	87	requested	accepted	35	2026-11-27 03:01:36.696+05
309	87	accepted	started	35	2026-11-27 09:03:00+05
310	87	started	completed	35	2026-11-27 10:03:38.571+05
311	88	\N	requested	3	2026-11-27 08:40:00+05
312	88	requested	accepted	30	2026-11-27 10:14:02.526+05
313	88	accepted	started	30	2026-11-27 17:30:00+05
314	88	started	completed	30	2026-11-27 18:29:04.285+05
315	89	\N	requested	1	2026-11-27 14:24:00+05
316	89	requested	accepted	35	2026-11-27 14:37:03.197+05
317	89	accepted	started	35	2026-11-27 15:33:00+05
318	89	started	completed	35	2026-11-27 16:03:00+05
319	90	\N	requested	19	2026-11-27 17:38:00+05
320	90	requested	accepted	26	2026-11-27 21:42:27.657+05
321	90	accepted	started	26	2026-11-28 08:02:00+05
322	90	started	completed	26	2026-11-28 09:01:04.285+05
323	91	\N	requested	2	2026-11-27 23:06:00+05
324	91	requested	accepted	28	2026-11-28 00:10:23.5+05
325	91	accepted	started	28	2026-11-28 07:49:00+05
326	91	started	completed	28	2026-11-28 08:37:21.428+05
327	92	\N	requested	10	2026-11-28 00:27:00+05
328	92	requested	accepted	33	2026-11-28 03:10:06.304+05
329	92	accepted	started	33	2026-11-28 09:18:00+05
330	92	started	completed	33	2026-11-28 09:48:30+05
331	93	\N	requested	22	2026-11-28 16:50:00+05
332	93	requested	accepted	35	2026-11-28 16:52:25.668+05
333	93	accepted	started	35	2026-11-28 17:20:00+05
334	93	started	completed	35	2026-11-28 18:24:38.571+05
335	94	\N	requested	23	2026-11-28 19:52:00+05
336	94	requested	accepted	29	2026-11-28 22:48:57.03+05
337	94	accepted	started	29	2026-11-29 10:03:00+05
338	94	started	completed	29	2026-11-29 11:05:55.714+05
339	95	\N	requested	12	2026-11-28 20:28:00+05
340	95	requested	accepted	28	2026-11-28 21:43:44.392+05
341	95	accepted	started	28	2026-11-29 09:23:00+05
342	95	started	completed	28	2026-11-29 10:15:51.428+05
343	96	\N	requested	11	2026-11-29 00:15:00+05
344	96	requested	accepted	35	2026-11-29 04:27:25.705+05
345	96	accepted	started	35	2026-11-29 10:21:00+05
346	96	started	completed	35	2026-11-29 11:24:55.714+05
347	97	\N	requested	3	2026-11-29 05:26:00+05
348	97	requested	accepted	33	2026-11-29 09:02:25.166+05
349	97	accepted	started	33	2026-11-29 20:10:00+05
350	97	started	completed	33	2026-11-29 21:26:42.857+05
351	98	\N	requested	24	2026-11-29 17:41:00+05
352	98	requested	accepted	29	2026-11-29 18:50:39.199+05
353	98	accepted	started	29	2026-11-30 07:42:00+05
354	98	started	completed	29	2026-11-30 08:16:25.714+05
355	99	\N	requested	4	2026-11-29 18:31:00+05
356	99	requested	accepted	29	2026-11-29 19:06:34.729+05
357	99	accepted	started	29	2026-11-29 20:44:00+05
358	99	started	completed	29	2026-11-29 21:39:38.571+05
359	100	\N	requested	1	2026-11-30 07:54:00+05
360	100	requested	cancelled	1	2026-11-30 09:49:24.761+05
361	101	\N	requested	21	2026-11-30 08:31:00+05
362	101	requested	cancelled	\N	2026-11-30 19:25:00+05
363	102	\N	requested	9	2026-12-01 07:48:00+05
364	102	requested	cancelled	\N	2026-12-01 19:05:00+05
365	103	\N	requested	14	2026-12-02 03:28:00+05
366	103	requested	accepted	34	2026-12-02 04:31:33.697+05
367	103	accepted	started	34	2026-12-02 08:44:00+05
368	103	started	completed	34	2026-12-02 09:18:00+05
369	104	\N	requested	22	2026-12-02 11:16:00+05
370	104	requested	accepted	30	2026-12-02 11:26:22.027+05
371	104	accepted	started	30	2026-12-02 11:45:00+05
372	104	started	completed	30	2026-12-02 12:14:04.285+05
373	105	\N	requested	2	2026-12-02 18:18:00+05
374	105	requested	accepted	34	2026-12-02 19:17:26.332+05
375	105	accepted	started	34	2026-12-02 20:53:00+05
376	105	started	completed	34	2026-12-02 21:13:12.857+05
377	106	\N	requested	5	2026-12-02 21:14:00+05
378	106	requested	accepted	30	2026-12-03 02:02:41.362+05
379	106	accepted	started	30	2026-12-03 11:17:00+05
380	106	started	completed	30	2026-12-03 11:25:00+05
381	107	\N	requested	1	2026-12-03 00:44:00+05
382	107	requested	accepted	35	2026-12-03 04:26:07.041+05
383	107	accepted	started	35	2026-12-03 11:03:00+05
384	107	started	completed	35	2026-12-03 12:03:34.285+05
385	108	\N	requested	22	2026-12-03 00:56:00+05
386	108	requested	accepted	29	2026-12-03 02:47:47.81+05
387	108	accepted	started	29	2026-12-03 11:58:00+05
388	108	started	completed	29	2026-12-03 12:25:04.285+05
389	109	\N	requested	2	2026-12-03 15:47:00+05
390	109	requested	accepted	28	2026-12-03 16:00:25.858+05
391	109	accepted	started	28	2026-12-03 16:24:00+05
392	109	started	completed	28	2026-12-03 17:22:17.142+05
393	110	\N	requested	16	2026-12-03 23:08:00+05
394	110	requested	accepted	28	2026-12-04 03:44:47.257+05
395	110	accepted	started	28	2026-12-04 11:16:00+05
396	110	started	completed	28	2026-12-04 12:05:51.428+05
397	111	\N	requested	11	2026-12-04 01:24:00+05
398	111	requested	accepted	28	2026-12-04 02:15:40.574+05
399	111	accepted	started	28	2026-12-04 07:56:00+05
400	111	started	completed	28	2026-12-04 08:48:21.428+05
401	112	\N	requested	16	2026-12-04 05:27:00+05
402	112	requested	accepted	33	2026-12-04 05:37:30.648+05
403	112	accepted	started	33	2026-12-04 07:39:00+05
404	112	started	completed	33	2026-12-04 08:22:12.857+05
405	113	\N	requested	19	2026-12-04 07:35:00+05
406	113	requested	accepted	29	2026-12-04 09:20:33.965+05
407	113	accepted	started	29	2026-12-04 15:10:00+05
408	113	started	completed	29	2026-12-04 16:17:51.428+05
409	114	\N	requested	5	2026-12-04 18:46:00+05
410	114	requested	accepted	33	2026-12-04 23:48:49.441+05
411	114	accepted	started	33	2026-12-05 08:49:00+05
412	114	started	completed	33	2026-12-05 09:16:42.857+05
413	115	\N	requested	19	2026-12-04 20:36:00+05
414	115	requested	accepted	34	2026-12-05 02:37:49.197+05
415	115	accepted	started	34	2026-12-05 10:04:00+05
416	115	started	completed	34	2026-12-05 10:33:38.571+05
417	116	\N	requested	10	2026-12-05 04:20:00+05
418	116	requested	accepted	32	2026-12-05 06:21:12.645+05
419	116	accepted	started	32	2026-12-05 10:27:00+05
420	116	started	completed	32	2026-12-05 11:08:04.285+05
421	117	\N	requested	1	2026-12-05 07:26:00+05
422	117	requested	cancelled	1	2026-12-05 08:13:42.052+05
423	118	\N	requested	16	2026-12-05 07:41:00+05
424	118	requested	accepted	30	2026-12-05 07:44:29.602+05
425	118	accepted	started	30	2026-12-05 08:31:00+05
426	118	started	completed	30	2026-12-05 09:27:12.857+05
427	119	\N	requested	2	2026-12-06 02:55:00+05
428	119	requested	accepted	35	2026-12-06 05:08:12.169+05
429	119	accepted	started	35	2026-12-06 09:22:00+05
430	119	started	completed	35	2026-12-06 09:37:38.571+05
431	120	\N	requested	24	2026-12-07 03:10:00+05
432	120	requested	accepted	30	2026-12-07 04:35:38.005+05
433	120	accepted	started	30	2026-12-07 11:17:00+05
434	120	started	completed	30	2026-12-07 12:14:47.142+05
435	121	\N	requested	13	2026-12-07 03:12:00+05
436	121	requested	cancelled	13	2026-12-07 07:53:52.864+05
437	122	\N	requested	19	2026-12-07 06:24:00+05
438	122	requested	accepted	34	2026-12-07 08:03:42.557+05
439	122	accepted	started	34	2026-12-07 16:00:00+05
440	122	started	completed	34	2026-12-07 16:25:08.571+05
441	123	\N	requested	7	2026-12-07 09:58:00+05
442	123	requested	accepted	32	2026-12-07 11:51:16.448+05
443	123	accepted	started	32	2026-12-07 15:28:00+05
444	123	started	completed	32	2026-12-07 16:27:30+05
445	124	\N	requested	1	2026-12-07 16:41:00+05
446	124	requested	cancelled	1	2026-12-07 17:48:32.433+05
447	125	\N	requested	1	2026-12-07 23:32:00+05
448	125	requested	cancelled	1	2026-12-08 03:11:26.398+05
449	126	\N	requested	9	2026-12-08 00:36:00+05
450	126	requested	accepted	26	2026-12-08 03:19:20.539+05
451	126	accepted	started	26	2026-12-08 08:33:00+05
452	126	started	completed	26	2026-12-08 09:16:21.428+05
453	127	\N	requested	5	2026-12-08 10:27:00+05
454	127	requested	accepted	33	2026-12-08 14:05:01.61+05
455	127	accepted	started	33	2026-12-08 21:55:00+05
456	127	started	completed	33	2026-12-08 22:49:42.857+05
457	128	\N	requested	9	2026-12-08 21:56:00+05
458	128	requested	cancelled	9	2026-12-09 01:08:27.836+05
459	129	\N	requested	25	2026-12-08 22:05:00+05
460	129	requested	accepted	34	2026-12-09 00:58:13.141+05
461	129	accepted	started	34	2026-12-09 07:42:00+05
462	129	started	completed	34	2026-12-09 08:13:42.857+05
463	130	\N	requested	13	2026-12-09 14:27:00+05
464	130	requested	accepted	30	2026-12-09 17:12:47.103+05
465	130	accepted	started	30	2026-12-09 21:17:00+05
466	130	started	completed	30	2026-12-09 22:03:08.571+05
467	131	\N	requested	6	2026-12-09 22:23:00+05
468	131	requested	accepted	35	2026-12-10 01:34:48.308+05
469	131	accepted	started	35	2026-12-10 10:24:00+05
470	131	started	completed	35	2026-12-10 11:12:47.142+05
471	132	\N	requested	1	2026-12-10 02:28:00+05
472	132	requested	accepted	32	2026-12-10 03:13:57.634+05
473	132	accepted	started	32	2026-12-10 07:23:00+05
474	132	started	completed	32	2026-12-10 08:27:00+05
475	133	\N	requested	1	2026-12-10 07:29:00+05
476	133	requested	accepted	29	2026-12-10 08:54:23.181+05
477	133	accepted	started	29	2026-12-10 19:13:00+05
478	133	started	completed	29	2026-12-10 19:57:21.428+05
479	134	\N	requested	21	2026-12-10 08:41:00+05
480	134	requested	accepted	32	2026-12-10 10:56:07.907+05
481	134	accepted	started	32	2026-12-10 20:09:00+05
482	134	started	completed	32	2026-12-10 21:06:25.714+05
483	135	\N	requested	12	2026-12-10 14:22:00+05
484	135	requested	cancelled	12	2026-12-10 15:13:01.261+05
485	136	\N	requested	2	2026-12-11 02:22:00+05
486	136	requested	accepted	33	2026-12-11 04:42:38.2+05
487	136	accepted	started	33	2026-12-11 09:55:00+05
488	136	started	completed	33	2026-12-11 10:59:21.428+05
489	137	\N	requested	2	2026-12-12 01:00:00+05
490	137	requested	accepted	27	2026-12-12 03:51:11.173+05
491	137	accepted	started	27	2026-12-12 10:36:00+05
492	137	started	completed	27	2026-12-12 11:08:08.571+05
493	138	\N	requested	16	2026-12-12 03:08:00+05
494	138	requested	accepted	30	2026-12-12 03:41:05.296+05
495	138	accepted	started	30	2026-12-12 09:18:00+05
496	138	started	completed	30	2026-12-12 10:00:55.714+05
497	139	\N	requested	25	2026-12-12 03:27:00+05
498	139	requested	accepted	31	2026-12-12 06:16:42.411+05
499	139	accepted	started	31	2026-12-12 10:55:00+05
500	139	started	completed	31	2026-12-12 11:09:25.714+05
501	140	\N	requested	9	2026-12-12 14:07:00+05
502	140	requested	cancelled	\N	2026-12-12 17:55:00+05
503	141	\N	requested	19	2026-12-12 15:49:00+05
504	141	requested	accepted	33	2026-12-12 15:56:42.509+05
505	141	accepted	started	33	2026-12-12 18:03:00+05
506	141	started	completed	33	2026-12-12 19:14:12.857+05
507	142	\N	requested	8	2026-12-13 00:45:00+05
508	142	requested	accepted	31	2026-12-13 03:24:18.275+05
509	142	accepted	started	31	2026-12-13 11:12:00+05
510	142	started	completed	31	2026-12-13 11:49:55.714+05
511	143	\N	requested	10	2026-12-13 07:05:00+05
512	143	requested	accepted	33	2026-12-13 12:02:10.535+05
513	143	accepted	started	33	2026-12-13 20:35:00+05
514	143	started	completed	33	2026-12-13 21:01:55.714+05
515	144	\N	requested	1	2026-12-13 07:53:00+05
516	144	requested	accepted	30	2026-12-13 09:30:10.739+05
517	144	accepted	started	30	2026-12-13 15:38:00+05
518	144	started	completed	30	2026-12-13 15:58:25.714+05
519	145	\N	requested	2	2026-12-13 19:56:00+05
520	145	requested	accepted	30	2026-12-14 00:25:53.75+05
521	145	accepted	started	30	2026-12-14 08:30:00+05
522	145	started	completed	30	2026-12-14 08:46:00+05
523	146	\N	requested	1	2026-12-14 22:08:00+05
524	146	requested	accepted	34	2026-12-15 02:43:42.015+05
525	146	accepted	started	34	2026-12-15 10:07:00+05
526	146	started	completed	34	2026-12-15 10:29:00+05
527	147	\N	requested	2	2026-12-15 06:20:00+05
528	147	requested	accepted	31	2026-12-15 08:32:07.079+05
529	147	accepted	started	31	2026-12-15 11:38:00+05
530	147	started	completed	31	2026-12-15 12:12:30+05
531	148	\N	requested	15	2026-12-16 01:07:00+05
532	148	requested	accepted	31	2026-12-16 04:43:55.436+05
533	148	accepted	started	31	2026-12-16 11:43:00+05
534	148	started	completed	31	2026-12-16 12:02:55.714+05
535	149	\N	requested	8	2026-12-16 04:24:00+05
536	149	requested	cancelled	8	2026-12-16 05:48:21.966+05
537	150	\N	requested	19	2026-12-16 05:43:00+05
538	150	requested	accepted	30	2026-12-16 06:27:35.418+05
539	150	accepted	started	30	2026-12-16 16:18:00+05
540	150	started	completed	30	2026-12-16 17:31:55.714+05
541	151	\N	requested	23	2026-12-16 09:17:00+05
542	151	requested	accepted	26	2026-12-16 11:09:36.269+05
543	151	accepted	started	26	2026-12-16 15:34:00+05
544	151	started	completed	26	2026-12-16 15:55:08.571+05
545	152	\N	requested	13	2026-12-16 23:34:00+05
546	152	requested	accepted	29	2026-12-17 02:24:00.848+05
547	152	accepted	started	29	2026-12-17 10:53:00+05
548	152	started	completed	29	2026-12-17 11:30:21.428+05
549	153	\N	requested	4	2026-12-17 06:21:00+05
550	153	requested	accepted	28	2026-12-17 06:47:24.319+05
551	153	accepted	started	28	2026-12-17 07:19:00+05
552	153	started	completed	28	2026-12-17 08:25:12.857+05
553	154	\N	requested	1	2026-12-17 14:43:00+05
554	154	requested	accepted	35	2026-12-17 14:49:17.679+05
555	154	accepted	started	35	2026-12-17 16:47:00+05
556	154	started	completed	35	2026-12-17 18:03:42.857+05
557	155	\N	requested	24	2026-12-17 17:37:00+05
558	155	requested	accepted	30	2026-12-17 18:47:47.439+05
559	155	accepted	started	30	2026-12-17 21:03:00+05
560	155	started	completed	30	2026-12-17 21:30:21.428+05
561	156	\N	requested	13	2026-12-18 02:44:00+05
562	156	requested	accepted	30	2026-12-18 03:34:14.334+05
563	156	accepted	started	30	2026-12-18 07:19:00+05
564	156	started	completed	30	2026-12-18 08:11:21.428+05
565	157	\N	requested	14	2026-12-18 07:15:00+05
566	157	requested	accepted	27	2026-12-18 07:49:43.723+05
567	157	accepted	started	27	2026-12-18 11:13:00+05
568	157	started	completed	27	2026-12-18 11:38:00+05
569	158	\N	requested	6	2026-12-18 08:33:00+05
570	158	requested	accepted	28	2026-12-18 09:06:14.246+05
571	158	accepted	started	28	2026-12-18 09:47:00+05
572	158	started	completed	28	2026-12-18 10:53:51.428+05
573	159	\N	requested	21	2026-12-19 01:49:00+05
574	159	requested	accepted	28	2026-12-19 02:42:46.472+05
575	159	accepted	started	28	2026-12-19 08:33:00+05
576	159	started	completed	28	2026-12-19 09:01:34.285+05
577	160	\N	requested	22	2026-12-19 04:26:00+05
578	160	requested	accepted	35	2026-12-19 05:26:58.636+05
579	160	accepted	started	35	2026-12-19 09:12:00+05
580	160	started	completed	35	2026-12-19 10:20:34.285+05
581	161	\N	requested	13	2026-12-19 09:00:00+05
582	161	requested	accepted	31	2026-12-19 09:28:12.457+05
583	161	accepted	started	31	2026-12-19 15:03:00+05
584	161	started	completed	31	2026-12-19 15:35:38.571+05
585	162	\N	requested	2	2026-12-19 09:00:00+05
586	162	requested	accepted	32	2026-12-19 09:02:36.115+05
587	162	accepted	started	32	2026-12-19 09:46:00+05
588	162	started	completed	32	2026-12-19 10:40:04.285+05
589	163	\N	requested	9	2026-12-19 11:28:00+05
590	163	requested	accepted	35	2026-12-19 14:25:44.117+05
591	163	accepted	started	35	2026-12-19 18:41:00+05
592	163	started	completed	35	2026-12-19 19:15:08.571+05
593	164	\N	requested	6	2026-12-19 12:14:00+05
594	164	requested	accepted	32	2026-12-19 13:08:24.368+05
595	164	accepted	started	32	2026-12-19 15:29:00+05
596	164	started	completed	32	2026-12-19 16:15:12.857+05
597	165	\N	requested	1	2026-12-20 04:57:00+05
598	165	requested	accepted	35	2026-12-20 06:26:35.375+05
599	165	accepted	started	35	2026-12-20 10:45:00+05
600	165	started	completed	35	2026-12-20 11:29:00+05
601	166	\N	requested	1	2026-12-20 07:27:00+05
602	166	requested	accepted	35	2026-12-20 10:32:09.694+05
603	166	accepted	started	35	2026-12-20 21:28:00+05
604	166	started	completed	35	2026-12-20 22:25:38.571+05
605	167	\N	requested	1	2026-12-20 15:39:00+05
606	167	requested	accepted	32	2026-12-20 16:21:47.003+05
607	167	accepted	started	32	2026-12-20 18:13:00+05
608	167	started	completed	32	2026-12-20 19:03:00+05
609	168	\N	requested	1	2026-12-20 21:55:00+05
610	168	requested	accepted	33	2026-12-21 02:46:51.966+05
611	168	accepted	started	33	2026-12-21 09:58:00+05
612	168	started	completed	33	2026-12-21 10:37:47.142+05
613	169	\N	requested	21	2026-12-21 15:50:00+05
614	169	requested	accepted	33	2026-12-21 15:57:18.362+05
615	169	accepted	started	33	2026-12-21 16:52:00+05
616	169	started	completed	33	2026-12-21 17:14:55.714+05
617	170	\N	requested	18	2026-12-21 19:55:00+05
618	170	requested	cancelled	\N	2026-12-22 10:25:00+05
619	171	\N	requested	2	2026-12-22 01:17:00+05
620	171	requested	accepted	31	2026-12-22 01:46:04.212+05
621	171	accepted	started	31	2026-12-22 08:26:00+05
622	171	started	completed	31	2026-12-22 08:31:00+05
623	172	\N	requested	25	2026-12-22 07:57:00+05
624	172	requested	accepted	31	2026-12-22 10:08:43.998+05
625	172	accepted	started	31	2026-12-22 16:11:00+05
626	172	started	completed	31	2026-12-22 16:46:55.714+05
627	173	\N	requested	3	2026-12-22 08:18:00+05
628	173	requested	accepted	26	2026-12-22 13:27:31.237+05
629	173	accepted	started	26	2026-12-22 20:26:00+05
630	173	started	completed	26	2026-12-22 21:20:17.142+05
631	174	\N	requested	17	2026-12-22 10:30:00+05
632	174	requested	accepted	30	2026-12-22 12:43:25.547+05
633	174	accepted	started	30	2026-12-22 15:52:00+05
634	174	started	completed	30	2026-12-22 16:43:51.428+05
635	175	\N	requested	1	2026-12-22 13:36:00+05
636	175	requested	accepted	27	2026-12-22 13:52:38.311+05
637	175	accepted	started	27	2026-12-22 16:24:00+05
638	175	started	completed	27	2026-12-22 17:02:38.571+05
639	176	\N	requested	12	2026-12-22 19:01:00+05
640	176	requested	accepted	35	2026-12-23 00:57:31.489+05
641	176	accepted	started	35	2026-12-23 08:12:00+05
642	176	started	completed	35	2026-12-23 08:34:25.714+05
643	177	\N	requested	2	2026-12-23 05:46:00+05
644	177	requested	accepted	27	2026-12-23 06:03:50.241+05
645	177	accepted	started	27	2026-12-23 08:28:00+05
646	177	started	completed	27	2026-12-23 08:54:00+05
647	178	\N	requested	13	2026-12-23 06:35:00+05
648	178	requested	accepted	34	2026-12-23 06:45:29.088+05
649	178	accepted	started	34	2026-12-23 09:29:00+05
650	178	started	completed	34	2026-12-23 09:46:42.857+05
651	179	\N	requested	1	2026-12-23 13:53:00+05
652	179	requested	accepted	32	2026-12-23 14:30:19.325+05
653	179	accepted	started	32	2026-12-23 15:28:00+05
654	179	started	completed	32	2026-12-23 16:13:17.142+05
655	180	\N	requested	15	2026-12-23 15:32:00+05
656	180	requested	accepted	35	2026-12-23 18:00:32.717+05
657	180	accepted	started	35	2026-12-23 21:35:00+05
658	180	started	completed	35	2026-12-23 22:21:00+05
659	181	\N	requested	3	2026-12-23 22:21:00+05
660	181	requested	accepted	27	2026-12-24 01:22:47.254+05
661	181	accepted	started	27	2026-12-24 07:10:00+05
662	181	started	completed	27	2026-12-24 07:39:21.428+05
663	182	\N	requested	6	2026-12-24 00:41:00+05
664	182	requested	cancelled	6	2026-12-24 09:46:36.874+05
665	183	\N	requested	2	2026-12-25 01:25:00+05
666	183	requested	cancelled	2	2026-12-25 12:13:31.499+05
667	184	\N	requested	4	2026-12-25 03:50:00+05
668	184	requested	cancelled	\N	2026-12-25 09:30:00+05
669	185	\N	requested	6	2026-12-25 19:31:00+05
670	185	requested	cancelled	6	2026-12-26 00:33:06.675+05
671	186	\N	requested	2	2026-12-25 21:16:00+05
672	186	requested	accepted	28	2026-12-25 22:45:46.86+05
673	186	accepted	started	28	2026-12-26 07:02:00+05
674	186	started	completed	28	2026-12-26 07:14:55.714+05
675	187	\N	requested	1	2026-12-25 22:02:00+05
676	187	requested	accepted	32	2026-12-26 03:01:15.062+05
677	187	accepted	started	32	2026-12-26 11:26:00+05
678	187	started	completed	32	2026-12-26 12:09:42.857+05
679	188	\N	requested	3	2026-12-26 06:48:00+05
680	188	requested	cancelled	\N	2026-12-26 08:20:00+05
681	189	\N	requested	10	2026-12-26 19:39:00+05
682	189	requested	accepted	32	2026-12-26 23:26:58.807+05
683	189	accepted	started	32	2026-12-27 08:48:00+05
684	189	started	completed	32	2026-12-27 09:11:17.142+05
685	190	\N	requested	20	2026-12-27 04:29:00+05
686	190	requested	accepted	30	2026-12-27 09:31:46.262+05
687	190	accepted	started	30	2026-12-27 17:28:00+05
688	190	started	completed	30	2026-12-27 18:11:47.142+05
689	191	\N	requested	19	2026-12-27 04:32:00+05
690	191	requested	accepted	35	2026-12-27 05:06:30.777+05
691	191	accepted	started	35	2026-12-27 08:26:00+05
692	191	started	completed	35	2026-12-27 08:53:00+05
693	192	\N	requested	9	2026-12-27 09:53:00+05
694	192	requested	accepted	33	2026-12-27 12:15:51.033+05
695	192	accepted	started	33	2026-12-27 16:58:00+05
696	192	started	completed	33	2026-12-27 17:45:51.428+05
697	193	\N	requested	3	2026-12-28 04:38:00+05
698	193	requested	accepted	34	2026-12-28 04:57:41.132+05
699	193	accepted	started	34	2026-12-28 07:31:00+05
700	193	started	completed	34	2026-12-28 08:04:00+05
701	194	\N	requested	10	2026-12-28 10:49:00+05
702	194	requested	accepted	33	2026-12-28 12:21:18.538+05
703	194	accepted	started	33	2026-12-28 20:38:00+05
704	194	started	completed	33	2026-12-28 21:48:55.714+05
705	195	\N	requested	1	2026-12-28 22:46:00+05
706	195	requested	accepted	26	2026-12-29 00:52:04.039+05
707	195	accepted	started	26	2026-12-29 11:14:00+05
708	195	started	completed	26	2026-12-29 12:05:34.285+05
709	196	\N	requested	2	2026-12-29 03:30:00+05
710	196	requested	accepted	30	2026-12-29 05:58:29.035+05
711	196	accepted	started	30	2026-12-29 10:17:00+05
712	196	started	completed	30	2026-12-29 11:12:55.714+05
713	197	\N	requested	11	2026-12-29 09:56:00+05
714	197	requested	accepted	32	2026-12-29 11:55:41.657+05
715	197	accepted	started	32	2026-12-29 18:02:00+05
716	197	started	completed	32	2026-12-29 18:47:42.857+05
717	198	\N	requested	14	2026-12-29 11:53:00+05
718	198	requested	accepted	33	2026-12-29 13:16:28.054+05
719	198	accepted	started	33	2026-12-29 16:16:00+05
720	198	started	completed	33	2026-12-29 16:32:00+05
721	199	\N	requested	2	2026-12-30 02:36:00+05
722	199	requested	accepted	34	2026-12-30 03:57:57.392+05
723	199	accepted	started	34	2026-12-30 16:30:00+05
724	199	started	completed	34	2026-12-30 16:50:17.142+05
725	200	\N	requested	5	2026-12-30 06:20:00+05
726	200	requested	accepted	32	2026-12-30 10:27:48.946+05
727	200	accepted	started	32	2026-12-30 19:02:00+05
728	200	started	completed	32	2026-12-30 19:50:21.428+05
729	201	\N	requested	13	2026-12-31 20:21:32.728+05
730	202	\N	requested	1	2026-12-31 20:22:32.728+05
731	202	requested	accepted	26	2026-12-31 20:28:59.471+05
732	203	\N	requested	8	2026-12-31 20:24:32.728+05
733	204	\N	requested	16	2026-12-31 20:34:32.728+05
734	205	\N	requested	19	2026-12-31 20:46:32.728+05
735	206	\N	requested	10	2026-12-31 20:52:32.728+05
736	207	\N	requested	2	2026-12-31 20:54:32.728+05
737	207	requested	accepted	27	2026-12-31 20:55:37.402+05
738	208	\N	requested	5	2026-12-31 20:57:32.728+05
\.


--
-- Data for Name: rides; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.rides (id, rider_id, driver_id, vehicle_id, pickup_id, dropoff_id, pickup_at, passengers, vehicle_type, distance_km, estimated_fare, final_fare, commission, cancel_fee, status, booked_by, request_key, cancel_reason, created_at, updated_at) FROM stdin;
1	15	\N	\N	165	278	2026-11-01 18:10:00+05	1	bike	12.1	327	\N	\N	0	cancelled	form	demo-1793487360000-1793538600000	rider	2026-11-01 03:56:00+05	2026-11-01 14:01:15.173+05
2	6	30	5	190	207	2026-11-02 21:00:00+05	1	car	24.4	1370	1370	137	0	completed	ai	demo-1793604840000-1793635200000	\N	2026-11-02 12:34:00+05	2026-11-02 21:56:17.142+05
3	11	\N	\N	187	1	2026-11-02 21:55:00+05	1	car	36.3	1965	\N	\N	0	cancelled	ai	demo-1793625300000-1793638500000	no_driver	2026-11-02 18:15:00+05	2026-11-02 22:10:00+05
4	22	28	3	132	195	2026-11-03 08:15:00+05	1	car	29.2	1610	1610	161	0	completed	ai	demo-1793648280000-1793675700000	\N	2026-11-03 00:38:00+05	2026-11-03 09:33:34.285+05
5	1	\N	\N	169	80	2026-11-03 16:20:00+05	1	bike	5.9	190	\N	\N	0	cancelled	ai	demo-1793656020000-1793704800000	no_driver	2026-11-03 02:47:00+05	2026-11-03 16:35:00+05
6	17	26	1	278	167	2026-11-03 08:40:00+05	1	car	23.6	1330	1330	133	0	completed	form	demo-1793656980000-1793677200000	\N	2026-11-03 03:03:00+05	2026-11-03 09:42:34.285+05
7	14	27	2	125	274	2026-11-03 09:50:00+05	1	bike	10.4	289	289	29	0	completed	form	demo-1793674260000-1793681400000	\N	2026-11-03 07:51:00+05	2026-11-03 10:22:17.142+05
8	9	33	8	180	278	2026-11-03 21:25:00+05	2	car	21.4	1220	1220	122	0	completed	form	demo-1793683740000-1793723100000	\N	2026-11-03 10:29:00+05	2026-11-03 22:23:51.428+05
9	6	28	3	278	196	2026-11-04 07:05:00+05	1	car	10.8	690	690	69	0	completed	form	demo-1793719020000-1793757900000	\N	2026-11-03 20:17:00+05	2026-11-04 07:37:08.571+05
10	10	\N	\N	49	196	2026-11-04 11:40:00+05	1	bike	11.8	320	\N	\N	0	cancelled	form	demo-1793756880000-1793774400000	no_driver	2026-11-04 06:48:00+05	2026-11-04 11:55:00+05
11	17	28	3	166	207	2026-11-04 17:50:00+05	1	car	21.3	1215	1215	122	0	completed	form	demo-1793792460000-1793796600000	\N	2026-11-04 16:41:00+05	2026-11-04 18:43:38.571+05
12	21	32	7	266	196	2026-11-05 10:25:00+05	1	car	17.8	1040	1040	104	0	completed	form	demo-1793824140000-1793856300000	\N	2026-11-05 01:29:00+05	2026-11-05 11:07:08.571+05
13	5	\N	\N	44	190	2026-11-05 09:35:00+05	2	car	11.1	705	\N	\N	0	cancelled	ai	demo-1793826660000-1793853300000	rider	2026-11-05 02:11:00+05	2026-11-05 04:35:51.847+05
14	19	30	5	34	85	2026-11-06 17:05:00+05	3	car	9.8	640	640	64	0	completed	form	demo-1793929080000-1793966700000	\N	2026-11-06 06:38:00+05	2026-11-06 17:40:00+05
15	10	33	8	44	187	2026-11-06 07:15:00+05	1	car	14.3	865	865	87	0	completed	form	demo-1793929980000-1793931300000	\N	2026-11-06 06:53:00+05	2026-11-06 07:59:38.571+05
16	12	26	1	254	166	2026-11-06 10:10:00+05	3	car	22.8	1290	1290	129	0	completed	ai	demo-1793932140000-1793941800000	\N	2026-11-06 07:29:00+05	2026-11-06 11:12:51.428+05
17	8	33	8	167	125	2026-11-06 16:05:00+05	1	car	12.9	795	795	80	0	completed	form	demo-1793957640000-1793963100000	\N	2026-11-06 14:34:00+05	2026-11-06 16:42:38.571+05
18	21	\N	\N	91	174	2026-11-07 08:35:00+05	1	car	13.1	805	\N	\N	0	cancelled	form	demo-1793986800000-1794022500000	no_driver	2026-11-06 22:40:00+05	2026-11-07 08:50:00+05
19	17	30	5	125	177	2026-11-07 08:30:00+05	1	car	6.0	450	450	45	0	completed	form	demo-1793995740000-1794022200000	\N	2026-11-07 01:09:00+05	2026-11-07 08:52:51.428+05
20	5	28	3	278	172	2026-11-07 08:00:00+05	1	car	12.3	765	765	77	0	completed	form	demo-1794009780000-1794020400000	\N	2026-11-07 05:03:00+05	2026-11-07 08:35:21.428+05
21	10	27	2	125	172	2026-11-07 10:35:00+05	1	bike	3.2	131	131	14	0	completed	ai	demo-1794010380000-1794029700000	\N	2026-11-07 05:13:00+05	2026-11-07 10:54:51.428+05
22	12	33	8	166	91	2026-11-07 20:20:00+05	2	car	3.5	325	325	33	0	completed	ai	demo-1794030480000-1794064800000	\N	2026-11-07 10:48:00+05	2026-11-07 20:44:30+05
23	22	\N	\N	208	180	2026-11-08 07:45:00+05	2	car	32.8	1790	\N	\N	0	cancelled	form	demo-1794057960000-1794105900000	rider	2026-11-07 18:26:00+05	2026-11-07 21:17:03.864+05
24	24	30	5	306	180	2026-11-08 10:30:00+05	1	car	22.6	1280	1280	128	0	completed	ai	demo-1794093660000-1794115800000	\N	2026-11-08 04:21:00+05	2026-11-08 11:28:25.714+05
25	12	\N	\N	51	187	2026-11-08 09:05:00+05	2	car	18.5	1075	\N	\N	0	cancelled	ai	demo-1794103380000-1794110700000	no_driver	2026-11-08 07:03:00+05	2026-11-08 09:20:00+05
26	5	35	10	196	85	2026-11-08 17:50:00+05	1	car	10.2	660	660	66	0	completed	form	demo-1794109380000-1794142200000	\N	2026-11-08 08:43:00+05	2026-11-08 18:24:51.428+05
27	18	35	10	306	190	2026-11-09 09:35:00+05	1	car	20.8	1190	1190	119	0	completed	ai	demo-1794175920000-1794198900000	\N	2026-11-09 03:12:00+05	2026-11-09 10:28:34.285+05
28	24	30	5	85	195	2026-11-09 11:45:00+05	1	car	26.9	1495	1495	150	0	completed	ai	demo-1794192720000-1794206700000	\N	2026-11-09 07:52:00+05	2026-11-09 12:56:38.571+05
29	20	35	10	196	202	2026-11-09 21:30:00+05	2	car	16.5	975	975	98	0	completed	ai	demo-1794210420000-1794241800000	\N	2026-11-09 12:47:00+05	2026-11-09 22:12:21.428+05
30	21	30	5	179	132	2026-11-09 21:55:00+05	1	car	23.0	1300	1300	130	0	completed	ai	demo-1794210900000-1794243300000	\N	2026-11-09 12:55:00+05	2026-11-09 22:49:17.142+05
31	14	\N	\N	34	271	2026-11-09 19:00:00+05	1	car	11.9	745	\N	\N	0	cancelled	ai	demo-1794230520000-1794232800000	rider	2026-11-09 18:22:00+05	2026-11-09 18:31:19.609+05
32	1	26	1	13	195	2026-11-10 10:40:00+05	1	car	27.8	1540	1540	154	0	completed	ai	demo-1794237360000-1794289200000	\N	2026-11-09 20:16:00+05	2026-11-10 11:46:34.285+05
33	15	34	9	75	274	2026-11-10 10:25:00+05	1	bike	12.2	329	329	33	0	completed	form	demo-1794237780000-1794288300000	\N	2026-11-09 20:23:00+05	2026-11-10 10:55:08.571+05
34	19	\N	\N	254	174	2026-11-10 08:10:00+05	1	car	23.6	1330	\N	\N	0	cancelled	form	demo-1794258780000-1794280200000	rider	2026-11-10 02:13:00+05	2026-11-10 05:12:03.964+05
35	2	30	5	170	208	2026-11-10 19:10:00+05	1	car	31.5	1725	1725	173	0	completed	ai	demo-1794317580000-1794319800000	\N	2026-11-10 18:33:00+05	2026-11-10 20:33:30+05
36	22	31	6	162	44	2026-11-10 21:25:00+05	1	bike	6.5	203	203	21	0	completed	form	demo-1794325800000-1794327900000	\N	2026-11-10 20:50:00+05	2026-11-10 21:48:55.714+05
37	7	31	6	125	162	2026-11-11 11:35:00+05	1	bike	6.0	192	192	20	0	completed	form	demo-1794343440000-1794378900000	\N	2026-11-11 01:44:00+05	2026-11-11 11:57:51.428+05
38	24	33	8	202	195	2026-11-11 08:40:00+05	2	car	51.0	2700	2700	270	0	completed	form	demo-1794351960000-1794368400000	\N	2026-11-11 04:06:00+05	2026-11-11 10:43:17.142+05
39	8	28	3	167	75	2026-11-11 19:35:00+05	1	car	15.1	905	905	91	0	completed	ai	demo-1794390120000-1794407700000	\N	2026-11-11 14:42:00+05	2026-11-11 20:07:21.428+05
40	21	\N	\N	195	49	2026-11-11 18:10:00+05	1	car	27.5	1525	\N	\N	0	cancelled	ai	demo-1794397980000-1794402600000	rider	2026-11-11 16:53:00+05	2026-11-11 17:42:23.599+05
41	21	35	10	172	292	2026-11-12 21:05:00+05	1	car	18.2	1060	1060	106	0	completed	form	demo-1794463740000-1794499500000	\N	2026-11-12 11:09:00+05	2026-11-12 21:50:00+05
42	2	27	2	75	175	2026-11-13 07:00:00+05	1	bike	4.5	159	159	16	0	completed	form	demo-1794519120000-1794535200000	\N	2026-11-13 02:32:00+05	2026-11-13 07:21:38.571+05
43	5	\N	\N	187	75	2026-11-13 15:15:00+05	1	bike	12.3	331	\N	\N	0	cancelled	form	demo-1794526320000-1794564900000	rider	2026-11-13 04:32:00+05	2026-11-13 09:18:34.38+05
44	1	33	8	171	254	2026-11-13 18:45:00+05	1	car	21.4	1220	1220	122	0	completed	ai	demo-1794531420000-1794577500000	\N	2026-11-13 05:57:00+05	2026-11-13 19:32:51.428+05
45	4	26	1	278	174	2026-11-13 09:25:00+05	1	car	17.1	1005	1005	101	0	completed	ai	demo-1794537300000-1794543900000	\N	2026-11-13 07:35:00+05	2026-11-13 10:08:38.571+05
46	17	30	5	175	122	2026-11-13 20:30:00+05	2	car	1.5	225	225	23	0	completed	form	demo-1794538800000-1794583800000	\N	2026-11-13 08:00:00+05	2026-11-13 20:41:12.857+05
47	8	30	5	132	274	2026-11-13 08:50:00+05	3	car	6.2	460	460	46	0	completed	ai	demo-1794540180000-1794541800000	\N	2026-11-13 08:23:00+05	2026-11-13 09:14:17.142+05
48	1	33	8	91	167	2026-11-13 11:45:00+05	3	car	25.2	1410	1410	141	0	completed	form	demo-1794548160000-1794552300000	\N	2026-11-13 10:36:00+05	2026-11-13 12:51:00+05
49	20	\N	\N	206	274	2026-11-14 11:05:00+05	1	bike	14.7	384	\N	\N	0	cancelled	form	demo-1794593640000-1794636300000	no_driver	2026-11-13 23:14:00+05	2026-11-14 11:20:00+05
50	25	33	8	206	162	2026-11-15 07:50:00+05	1	car	19.7	1135	1135	114	0	completed	form	demo-1794707640000-1794711000000	\N	2026-11-15 06:54:00+05	2026-11-15 08:40:12.857+05
51	2	33	8	1	29	2026-11-15 10:50:00+05	1	car	30.3	1665	1665	167	0	completed	ai	demo-1794713340000-1794721800000	\N	2026-11-15 08:29:00+05	2026-11-15 12:12:55.714+05
52	10	28	3	170	85	2026-11-15 19:50:00+05	2	car	7.3	515	515	52	0	completed	form	demo-1794741000000-1794754200000	\N	2026-11-15 16:10:00+05	2026-11-15 20:13:38.571+05
53	8	30	5	80	167	2026-11-16 10:40:00+05	1	car	17.9	1045	1045	105	0	completed	form	demo-1794755700000-1794807600000	\N	2026-11-15 20:15:00+05	2026-11-16 11:32:21.428+05
54	1	28	3	75	187	2026-11-16 11:40:00+05	2	car	12.3	765	765	77	0	completed	form	demo-1794761400000-1794811200000	\N	2026-11-15 21:50:00+05	2026-11-16 12:08:21.428+05
55	7	26	1	204	274	2026-11-16 10:55:00+05	3	car	12.0	750	750	75	0	completed	form	demo-1794763860000-1794808500000	\N	2026-11-15 22:31:00+05	2026-11-16 11:32:42.857+05
56	7	\N	\N	170	266	2026-11-16 20:20:00+05	1	car	27.3	1515	\N	\N	0	cancelled	ai	demo-1794826620000-1794842400000	rider	2026-11-16 15:57:00+05	2026-11-16 19:22:28.654+05
57	9	32	7	206	29	2026-11-17 08:55:00+05	1	car	20.7	1185	1185	119	0	completed	form	demo-1794841620000-1794887700000	\N	2026-11-16 20:07:00+05	2026-11-17 09:44:21.428+05
58	1	30	5	278	34	2026-11-17 08:15:00+05	1	car	19.3	1115	1115	112	0	completed	form	demo-1794880980000-1794885300000	\N	2026-11-17 07:03:00+05	2026-11-17 09:13:21.428+05
59	7	28	3	204	29	2026-11-18 10:30:00+05	2	car	17.4	1020	1020	102	0	completed	form	demo-1794928500000-1794979800000	\N	2026-11-17 20:15:00+05	2026-11-18 11:21:17.142+05
60	1	34	9	254	165	2026-11-18 09:50:00+05	1	bike	12.6	338	338	34	0	completed	ai	demo-1794934020000-1794977400000	\N	2026-11-17 21:47:00+05	2026-11-18 10:29:00+05
61	5	33	8	162	122	2026-11-18 16:30:00+05	1	car	6.6	480	480	48	0	completed	ai	demo-1794968700000-1795001400000	\N	2026-11-18 07:25:00+05	2026-11-18 16:58:08.571+05
62	21	31	6	171	85	2026-11-18 19:30:00+05	1	bike	2.8	122	122	13	0	completed	form	demo-1794986820000-1795012200000	\N	2026-11-18 12:27:00+05	2026-11-18 19:42:00+05
63	2	\N	\N	49	274	2026-11-19 08:05:00+05	2	car	13.3	815	\N	\N	0	cancelled	form	demo-1795007100000-1795057500000	rider	2026-11-18 18:05:00+05	2026-11-18 21:25:10.001+05
64	9	32	7	172	122	2026-11-19 15:20:00+05	1	car	2.9	295	295	30	0	completed	form	demo-1795041660000-1795083600000	\N	2026-11-19 03:41:00+05	2026-11-19 15:34:12.857+05
65	2	34	9	132	172	2026-11-19 10:20:00+05	1	bike	3.1	129	129	13	0	completed	form	demo-1795046640000-1795065600000	\N	2026-11-19 05:04:00+05	2026-11-19 10:39:38.571+05
66	15	32	7	175	199	2026-11-19 18:20:00+05	2	car	9.0	600	600	60	0	completed	form	demo-1795092060000-1795094400000	\N	2026-11-19 17:41:00+05	2026-11-19 18:44:17.142+05
67	3	29	4	132	165	2026-11-20 09:00:00+05	1	car	13.9	845	845	85	0	completed	form	demo-1795117140000-1795147200000	\N	2026-11-20 00:39:00+05	2026-11-20 09:39:47.142+05
68	10	26	1	165	44	2026-11-20 16:20:00+05	2	car	18.4	1070	1070	107	0	completed	ai	demo-1795150860000-1795173600000	\N	2026-11-20 10:01:00+05	2026-11-20 17:07:25.714+05
69	2	27	2	165	254	2026-11-20 21:15:00+05	1	bike	12.6	338	338	34	0	completed	form	demo-1795152960000-1795191300000	\N	2026-11-20 10:36:00+05	2026-11-20 21:52:00+05
70	4	34	9	49	162	2026-11-21 07:00:00+05	1	bike	9.8	276	276	28	0	completed	ai	demo-1795173060000-1795226400000	\N	2026-11-20 16:11:00+05	2026-11-21 07:37:00+05
71	5	30	5	39	274	2026-11-21 10:00:00+05	2	car	15.4	920	920	92	0	completed	form	demo-1795198920000-1795237200000	\N	2026-11-20 23:22:00+05	2026-11-21 10:37:00+05
72	1	35	10	29	75	2026-11-21 20:05:00+05	1	car	7.9	545	545	55	0	completed	form	demo-1795258620000-1795273500000	\N	2026-11-21 15:57:00+05	2026-11-21 20:33:55.714+05
73	19	32	7	271	162	2026-11-22 09:40:00+05	2	car	10.9	695	695	70	0	completed	ai	demo-1795290360000-1795322400000	\N	2026-11-22 00:46:00+05	2026-11-22 10:11:21.428+05
74	23	\N	\N	206	174	2026-11-23 11:55:00+05	1	car	19.4	1120	\N	\N	0	cancelled	ai	demo-1795383360000-1795416900000	rider	2026-11-23 02:36:00+05	2026-11-23 08:08:10.72+05
75	1	26	1	85	170	2026-11-24 07:40:00+05	2	car	7.3	515	515	52	0	completed	form	demo-1795477320000-1795488000000	\N	2026-11-24 04:42:00+05	2026-11-24 08:03:38.571+05
76	11	34	9	165	125	2026-11-24 20:45:00+05	1	bike	10.1	283	283	29	0	completed	ai	demo-1795490460000-1795535100000	\N	2026-11-24 08:21:00+05	2026-11-24 21:12:38.571+05
77	16	\N	\N	44	177	2026-11-25 08:55:00+05	1	car	4.8	390	\N	\N	0	cancelled	ai	demo-1795546140000-1795578900000	rider	2026-11-24 23:49:00+05	2026-11-25 02:46:10.284+05
78	25	29	4	39	171	2026-11-25 11:05:00+05	1	car	8.4	570	570	57	0	completed	ai	demo-1795558860000-1795586700000	\N	2026-11-25 03:21:00+05	2026-11-25 11:34:00+05
79	2	\N	\N	202	170	2026-11-25 10:15:00+05	1	car	19.5	1125	\N	\N	0	cancelled	form	demo-1795568220000-1795583700000	no_driver	2026-11-25 05:57:00+05	2026-11-25 10:30:00+05
80	2	26	1	202	174	2026-11-26 07:20:00+05	3	car	16.8	990	990	99	0	completed	form	demo-1795609560000-1795659600000	\N	2026-11-25 17:26:00+05	2026-11-26 08:08:00+05
81	15	26	1	292	195	2026-11-26 10:35:00+05	2	car	29.1	1605	1605	161	0	completed	form	demo-1795624200000-1795671300000	\N	2026-11-25 21:30:00+05	2026-11-26 11:48:21.428+05
82	14	\N	\N	175	49	2026-11-26 15:15:00+05	2	car	9.4	620	\N	\N	0	cancelled	ai	demo-1795646280000-1795688100000	rider	2026-11-26 03:38:00+05	2026-11-26 09:43:30.441+05
83	25	31	6	179	207	2026-11-26 16:55:00+05	1	bike	7.3	221	221	23	0	completed	form	demo-1795652400000-1795694100000	\N	2026-11-26 05:20:00+05	2026-11-26 17:21:38.571+05
84	6	32	7	268	196	2026-11-26 11:10:00+05	2	car	23.3	1315	1315	132	0	completed	ai	demo-1795667160000-1795673400000	\N	2026-11-26 09:26:00+05	2026-11-26 12:02:55.714+05
85	17	26	1	179	13	2026-11-26 19:50:00+05	2	car	33.3	1815	1815	182	0	completed	ai	demo-1795681080000-1795704600000	\N	2026-11-26 13:18:00+05	2026-11-26 21:06:21.428+05
86	9	34	9	278	171	2026-11-27 09:30:00+05	1	bike	13.1	349	349	35	0	completed	ai	demo-1795702560000-1795753800000	\N	2026-11-26 19:16:00+05	2026-11-27 10:09:04.285+05
87	16	35	10	85	195	2026-11-27 09:00:00+05	1	car	26.9	1495	1495	150	0	completed	form	demo-1795725960000-1795752000000	\N	2026-11-27 01:46:00+05	2026-11-27 10:03:38.571+05
88	3	30	5	29	207	2026-11-27 17:25:00+05	1	car	24.3	1365	1365	137	0	completed	form	demo-1795750800000-1795782300000	\N	2026-11-27 08:40:00+05	2026-11-27 18:29:04.285+05
89	1	35	10	165	254	2026-11-27 15:35:00+05	1	car	12.6	780	780	78	0	completed	ai	demo-1795771440000-1795775700000	\N	2026-11-27 14:24:00+05	2026-11-27 16:03:00+05
90	19	26	1	206	170	2026-11-28 08:00:00+05	2	car	22.9	1295	1295	130	0	completed	ai	demo-1795783080000-1795834800000	\N	2026-11-27 17:38:00+05	2026-11-28 09:01:04.285+05
91	2	28	3	269	190	2026-11-28 07:45:00+05	1	car	20.7	1185	1185	119	0	completed	form	demo-1795802760000-1795833900000	\N	2026-11-27 23:06:00+05	2026-11-28 08:37:21.428+05
92	10	33	8	271	34	2026-11-28 09:20:00+05	1	car	11.9	745	745	75	0	completed	form	demo-1795807620000-1795839600000	\N	2026-11-28 00:27:00+05	2026-11-28 09:48:30+05
93	22	35	10	162	266	2026-11-28 17:20:00+05	3	car	25.5	1425	1425	143	0	completed	ai	demo-1795866600000-1795868400000	\N	2026-11-28 16:50:00+05	2026-11-28 18:24:38.571+05
94	23	29	4	292	162	2026-11-29 10:00:00+05	1	car	24.7	1385	1385	139	0	completed	form	demo-1795877520000-1795928400000	\N	2026-11-28 19:52:00+05	2026-11-29 11:05:55.714+05
95	12	28	3	306	169	2026-11-29 09:15:00+05	3	car	21.4	1220	1220	122	0	completed	ai	demo-1795879680000-1795925700000	\N	2026-11-28 20:28:00+05	2026-11-29 10:15:51.428+05
96	11	35	10	266	180	2026-11-29 10:15:00+05	3	car	28.9	1595	1595	160	0	completed	ai	demo-1795893300000-1795929300000	\N	2026-11-29 00:15:00+05	2026-11-29 11:24:55.714+05
97	3	33	8	195	122	2026-11-29 20:05:00+05	1	car	34.4	1870	1870	187	0	completed	form	demo-1795911960000-1795964700000	\N	2026-11-29 05:26:00+05	2026-11-29 21:26:42.857+05
98	24	29	4	207	165	2026-11-30 07:45:00+05	2	car	11.4	720	720	72	0	completed	form	demo-1795956060000-1796006700000	\N	2026-11-29 17:41:00+05	2026-11-30 08:16:25.714+05
99	4	29	4	162	207	2026-11-29 20:45:00+05	1	car	22.7	1285	1285	129	0	completed	ai	demo-1795959060000-1795967100000	\N	2026-11-29 18:31:00+05	2026-11-29 21:39:38.571+05
100	1	\N	\N	206	175	2026-11-30 10:25:00+05	1	car	15.6	930	\N	\N	0	cancelled	ai	demo-1796007240000-1796016300000	rider	2026-11-30 07:54:00+05	2026-11-30 09:49:24.761+05
101	21	\N	\N	171	1	2026-11-30 19:10:00+05	1	car	23.1	1305	\N	\N	0	cancelled	form	demo-1796009460000-1796047800000	no_driver	2026-11-30 08:31:00+05	2026-11-30 19:25:00+05
102	9	\N	\N	29	44	2026-12-01 18:50:00+05	1	bike	9.1	261	\N	\N	0	cancelled	form	demo-1796093280000-1796133000000	no_driver	2026-12-01 07:48:00+05	2026-12-01 19:05:00+05
103	14	34	9	254	165	2026-12-02 08:40:00+05	1	bike	12.6	338	338	34	0	completed	form	demo-1796164080000-1796182800000	\N	2026-12-02 03:28:00+05	2026-12-02 09:18:00+05
104	22	30	5	271	165	2026-12-02 11:40:00+05	1	car	10.3	665	665	67	0	completed	ai	demo-1796192160000-1796193600000	\N	2026-12-02 11:16:00+05	2026-12-02 12:14:04.285+05
105	2	34	9	166	51	2026-12-02 20:55:00+05	1	bike	5.7	186	186	19	0	completed	form	demo-1796217480000-1796226900000	\N	2026-12-02 18:18:00+05	2026-12-02 21:13:12.857+05
106	5	30	5	199	165	2026-12-03 11:15:00+05	1	car	2.8	290	290	29	0	completed	ai	demo-1796228040000-1796278500000	\N	2026-12-02 21:14:00+05	2026-12-03 11:25:00+05
107	1	35	10	278	167	2026-12-03 11:00:00+05	2	car	23.6	1330	1330	133	0	completed	form	demo-1796240640000-1796277600000	\N	2026-12-03 00:44:00+05	2026-12-03 12:03:34.285+05
108	22	29	4	199	190	2026-12-03 11:50:00+05	2	car	11.7	735	735	74	0	completed	ai	demo-1796241360000-1796280600000	\N	2026-12-03 00:56:00+05	2026-12-03 12:25:04.285+05
109	2	28	3	177	254	2026-12-03 16:20:00+05	2	car	24.4	1370	1370	137	0	completed	form	demo-1796294820000-1796296800000	\N	2026-12-03 15:47:00+05	2026-12-03 17:22:17.142+05
110	16	28	3	306	170	2026-12-04 11:10:00+05	2	car	21.4	1220	1220	122	0	completed	form	demo-1796321280000-1796364600000	\N	2026-12-03 23:08:00+05	2026-12-04 12:05:51.428+05
111	11	28	3	199	179	2026-12-04 07:50:00+05	1	car	20.7	1185	1185	119	0	completed	form	demo-1796329440000-1796352600000	\N	2026-12-04 01:24:00+05	2026-12-04 08:48:21.428+05
112	16	33	8	278	162	2026-12-04 07:40:00+05	2	car	18.3	1065	1065	107	0	completed	form	demo-1796344020000-1796352000000	\N	2026-12-04 05:27:00+05	2026-12-04 08:22:12.857+05
113	19	29	4	179	85	2026-12-04 15:05:00+05	1	car	28.4	1570	1570	157	0	completed	ai	demo-1796351700000-1796378700000	\N	2026-12-04 07:35:00+05	2026-12-04 16:17:51.428+05
114	5	33	8	13	162	2026-12-05 08:45:00+05	1	car	10.6	680	680	68	0	completed	form	demo-1796391960000-1796442300000	\N	2026-12-04 18:46:00+05	2026-12-05 09:16:42.857+05
115	19	34	9	125	167	2026-12-05 10:05:00+05	1	bike	12.9	344	344	35	0	completed	ai	demo-1796398560000-1796447100000	\N	2026-12-04 20:36:00+05	2026-12-05 10:33:38.571+05
116	10	32	7	204	190	2026-12-05 10:25:00+05	3	car	17.3	1015	1015	102	0	completed	form	demo-1796426400000-1796448300000	\N	2026-12-05 04:20:00+05	2026-12-05 11:08:04.285+05
117	1	\N	\N	80	166	2026-12-05 09:50:00+05	1	bike	5.4	179	\N	\N	0	cancelled	form	demo-1796437560000-1796446200000	rider	2026-12-05 07:26:00+05	2026-12-05 08:13:42.052+05
118	16	30	5	13	165	2026-12-05 08:25:00+05	1	car	22.5	1275	1275	128	0	completed	ai	demo-1796438460000-1796441100000	\N	2026-12-05 07:41:00+05	2026-12-05 09:27:12.857+05
119	2	35	10	75	175	2026-12-06 09:25:00+05	3	car	4.5	375	375	38	0	completed	form	demo-1796507700000-1796531100000	\N	2026-12-06 02:55:00+05	2026-12-06 09:37:38.571+05
120	24	30	5	268	166	2026-12-07 11:15:00+05	1	car	23.7	1335	1335	134	0	completed	ai	demo-1796595000000-1796624100000	\N	2026-12-07 03:10:00+05	2026-12-07 12:14:47.142+05
121	13	\N	\N	292	174	2026-12-07 09:10:00+05	1	car	23.2	1310	\N	\N	0	cancelled	form	demo-1796595120000-1796616600000	rider	2026-12-07 03:12:00+05	2026-12-07 07:53:52.864+05
122	19	34	9	187	39	2026-12-07 15:55:00+05	1	bike	10.8	298	298	30	0	completed	ai	demo-1796606640000-1796640900000	\N	2026-12-07 06:24:00+05	2026-12-07 16:25:08.571+05
123	7	32	7	171	1	2026-12-07 15:30:00+05	1	car	23.1	1305	1305	131	0	completed	form	demo-1796619480000-1796639400000	\N	2026-12-07 09:58:00+05	2026-12-07 16:27:30+05
124	1	\N	\N	180	254	2026-12-07 19:45:00+05	3	car	28.0	1550	\N	\N	0	cancelled	form	demo-1796643660000-1796654700000	rider	2026-12-07 16:41:00+05	2026-12-07 17:48:32.433+05
125	1	\N	\N	269	196	2026-12-08 10:00:00+05	1	car	10.4	670	\N	\N	0	cancelled	form	demo-1796668320000-1796706000000	rider	2026-12-07 23:32:00+05	2026-12-08 03:11:26.398+05
126	9	26	1	306	171	2026-12-08 08:25:00+05	1	car	16.5	975	975	98	0	completed	form	demo-1796672160000-1796700300000	\N	2026-12-08 00:36:00+05	2026-12-08 09:16:21.428+05
127	5	33	8	174	292	2026-12-08 21:50:00+05	2	car	23.2	1310	1310	131	0	completed	ai	demo-1796707620000-1796748600000	\N	2026-12-08 10:27:00+05	2026-12-08 22:49:42.857+05
128	9	\N	\N	75	169	2026-12-09 09:30:00+05	1	bike	3.8	144	\N	\N	0	cancelled	form	demo-1796748960000-1796790600000	rider	2026-12-08 21:56:00+05	2026-12-09 01:08:27.836+05
129	25	34	9	204	274	2026-12-09 07:35:00+05	1	bike	12.0	324	324	33	0	completed	ai	demo-1796749500000-1796783700000	\N	2026-12-08 22:05:00+05	2026-12-09 08:13:42.857+05
130	13	30	5	175	207	2026-12-09 21:10:00+05	1	car	17.8	1040	1040	104	0	completed	ai	demo-1796808420000-1796832600000	\N	2026-12-09 14:27:00+05	2026-12-09 22:03:08.571+05
131	6	35	10	269	180	2026-12-10 10:20:00+05	2	car	19.5	1125	1125	113	0	completed	ai	demo-1796836980000-1796880000000	\N	2026-12-09 22:23:00+05	2026-12-10 11:12:47.142+05
132	1	32	7	91	167	2026-12-10 07:25:00+05	1	car	25.2	1410	1410	141	0	completed	form	demo-1796851680000-1796869500000	\N	2026-12-10 02:28:00+05	2026-12-10 08:27:00+05
133	1	29	4	34	278	2026-12-10 19:10:00+05	2	car	19.3	1115	1115	112	0	completed	ai	demo-1796869740000-1796911800000	\N	2026-12-10 07:29:00+05	2026-12-10 19:57:21.428+05
134	21	32	7	180	306	2026-12-10 20:05:00+05	1	car	22.6	1280	1280	128	0	completed	ai	demo-1796874060000-1796915100000	\N	2026-12-10 08:41:00+05	2026-12-10 21:06:25.714+05
135	12	\N	\N	174	49	2026-12-10 16:05:00+05	2	car	8.1	555	\N	\N	0	cancelled	ai	demo-1796894520000-1796900700000	rider	2026-12-10 14:22:00+05	2026-12-10 15:13:01.261+05
136	2	33	8	207	180	2026-12-11 09:50:00+05	1	car	26.3	1465	1465	147	0	completed	ai	demo-1796937720000-1796964600000	\N	2026-12-11 02:22:00+05	2026-12-11 10:59:21.428+05
137	2	27	2	39	187	2026-12-12 10:35:00+05	1	bike	10.8	298	298	30	0	completed	form	demo-1797019200000-1797053700000	\N	2026-12-12 01:00:00+05	2026-12-12 11:08:08.571+05
138	16	30	5	306	177	2026-12-12 09:10:00+05	3	car	19.1	1105	1105	111	0	completed	ai	demo-1797026880000-1797048600000	\N	2026-12-12 03:08:00+05	2026-12-12 10:00:55.714+05
139	25	31	6	202	167	2026-12-12 10:55:00+05	1	bike	5.8	188	188	19	0	completed	form	demo-1797028020000-1797054900000	\N	2026-12-12 03:27:00+05	2026-12-12 11:09:25.714+05
140	9	\N	\N	29	254	2026-12-12 17:40:00+05	2	car	25.9	1445	\N	\N	0	cancelled	form	demo-1797066420000-1797079200000	no_driver	2026-12-12 14:07:00+05	2026-12-12 17:55:00+05
141	19	33	8	29	208	2026-12-12 18:05:00+05	1	car	30.9	1695	1695	170	0	completed	ai	demo-1797072540000-1797080700000	\N	2026-12-12 15:49:00+05	2026-12-12 19:14:12.857+05
142	8	31	6	80	187	2026-12-13 11:15:00+05	1	bike	14.9	388	388	39	0	completed	form	demo-1797104700000-1797142500000	\N	2026-12-13 00:45:00+05	2026-12-13 11:49:55.714+05
143	10	33	8	29	80	2026-12-13 20:30:00+05	2	car	10.7	685	685	69	0	completed	ai	demo-1797127500000-1797175800000	\N	2026-12-13 07:05:00+05	2026-12-13 21:01:55.714+05
144	1	30	5	167	202	2026-12-13 15:30:00+05	1	car	5.8	440	440	44	0	completed	form	demo-1797130380000-1797157800000	\N	2026-12-13 07:53:00+05	2026-12-13 15:58:25.714+05
145	2	30	5	278	274	2026-12-14 08:30:00+05	2	car	5.6	430	430	43	0	completed	form	demo-1797173760000-1797219000000	\N	2026-12-13 19:56:00+05	2026-12-14 08:46:00+05
146	1	34	9	271	175	2026-12-15 10:10:00+05	1	bike	5.6	184	184	19	0	completed	form	demo-1797268080000-1797311400000	\N	2026-12-14 22:08:00+05	2026-12-15 10:29:00+05
147	2	31	6	49	274	2026-12-15 11:40:00+05	1	bike	13.3	353	353	36	0	completed	form	demo-1797297600000-1797316800000	\N	2026-12-15 06:20:00+05	2026-12-15 12:12:30+05
148	15	31	6	125	174	2026-12-16 11:45:00+05	1	bike	5.1	173	173	18	0	completed	ai	demo-1797365220000-1797403500000	\N	2026-12-16 01:07:00+05	2026-12-16 12:02:55.714+05
149	8	\N	\N	254	190	2026-12-16 10:05:00+05	1	car	25.9	1445	\N	\N	0	cancelled	ai	demo-1797377040000-1797397500000	rider	2026-12-16 04:24:00+05	2026-12-16 05:48:21.966+05
150	19	30	5	34	268	2026-12-16 16:15:00+05	3	car	31.7	1735	1735	174	0	completed	form	demo-1797381780000-1797419700000	\N	2026-12-16 05:43:00+05	2026-12-16 17:31:55.714+05
151	23	26	1	162	122	2026-12-16 15:30:00+05	1	car	6.6	480	480	48	0	completed	form	demo-1797394620000-1797417000000	\N	2026-12-16 09:17:00+05	2026-12-16 15:55:08.571+05
152	13	29	4	202	196	2026-12-17 10:45:00+05	3	car	16.5	975	975	98	0	completed	form	demo-1797446040000-1797486300000	\N	2026-12-16 23:34:00+05	2026-12-17 11:30:21.428+05
153	4	28	3	51	195	2026-12-17 07:20:00+05	1	car	26.7	1485	1485	149	0	completed	form	demo-1797470460000-1797474000000	\N	2026-12-17 06:21:00+05	2026-12-17 08:25:12.857+05
154	1	35	10	29	268	2026-12-17 16:45:00+05	2	car	33.0	1800	1800	180	0	completed	form	demo-1797500580000-1797507900000	\N	2026-12-17 14:43:00+05	2026-12-17 18:03:42.857+05
155	24	30	5	166	125	2026-12-17 20:55:00+05	1	car	10.9	695	695	70	0	completed	ai	demo-1797511020000-1797522900000	\N	2026-12-17 17:37:00+05	2026-12-17 21:30:21.428+05
156	13	30	5	266	171	2026-12-18 07:20:00+05	1	car	20.7	1185	1185	119	0	completed	form	demo-1797543840000-1797560400000	\N	2026-12-18 02:44:00+05	2026-12-18 08:11:21.428+05
157	14	27	2	132	162	2026-12-18 11:15:00+05	1	bike	9.8	276	276	28	0	completed	ai	demo-1797560100000-1797574500000	\N	2026-12-18 07:15:00+05	2026-12-18 11:38:00+05
158	6	28	3	208	174	2026-12-18 09:50:00+05	2	car	28.4	1570	1570	157	0	completed	ai	demo-1797564780000-1797569400000	\N	2026-12-18 08:33:00+05	2026-12-18 10:53:51.428+05
159	21	28	3	80	274	2026-12-19 08:30:00+05	3	car	11.0	700	700	70	0	completed	form	demo-1797626940000-1797651000000	\N	2026-12-19 01:49:00+05	2026-12-19 09:01:34.285+05
160	22	35	10	132	195	2026-12-19 09:10:00+05	2	car	29.2	1610	1610	161	0	completed	form	demo-1797636360000-1797653400000	\N	2026-12-19 04:26:00+05	2026-12-19 10:20:34.285+05
161	13	31	6	187	44	2026-12-19 15:00:00+05	1	bike	14.3	375	375	38	0	completed	ai	demo-1797652800000-1797674400000	\N	2026-12-19 09:00:00+05	2026-12-19 15:35:38.571+05
162	2	32	7	51	165	2026-12-19 09:45:00+05	2	car	21.5	1225	1225	123	0	completed	form	demo-1797652800000-1797655500000	\N	2026-12-19 09:00:00+05	2026-12-19 10:40:04.285+05
163	9	35	10	190	13	2026-12-19 18:35:00+05	1	car	15.0	900	900	90	0	completed	ai	demo-1797661680000-1797687300000	\N	2026-12-19 11:28:00+05	2026-12-19 19:15:08.571+05
164	6	32	7	174	306	2026-12-19 15:25:00+05	3	car	18.3	1065	1065	107	0	completed	form	demo-1797664440000-1797675900000	\N	2026-12-19 12:14:00+05	2026-12-19 16:15:12.857+05
165	1	35	10	202	174	2026-12-20 10:45:00+05	1	car	16.8	990	990	99	0	completed	ai	demo-1797724620000-1797745500000	\N	2026-12-20 04:57:00+05	2026-12-20 11:29:00+05
166	1	35	10	34	254	2026-12-20 21:25:00+05	3	car	25.5	1425	1425	143	0	completed	form	demo-1797733620000-1797783900000	\N	2026-12-20 07:27:00+05	2026-12-20 22:25:38.571+05
167	1	32	7	187	254	2026-12-20 18:05:00+05	2	car	22.4	1270	1270	127	0	completed	ai	demo-1797763140000-1797771900000	\N	2026-12-20 15:39:00+05	2026-12-20 19:03:00+05
168	1	33	8	254	196	2026-12-21 10:00:00+05	2	car	16.7	985	985	99	0	completed	form	demo-1797785700000-1797829200000	\N	2026-12-20 21:55:00+05	2026-12-21 10:37:47.142+05
169	21	33	8	162	44	2026-12-21 16:50:00+05	1	car	6.5	475	475	48	0	completed	ai	demo-1797850200000-1797853800000	\N	2026-12-21 15:50:00+05	2026-12-21 17:14:55.714+05
170	18	\N	\N	278	174	2026-12-22 10:10:00+05	1	car	17.1	1005	\N	\N	0	cancelled	form	demo-1797864900000-1797916200000	no_driver	2026-12-21 19:55:00+05	2026-12-22 10:25:00+05
171	2	31	6	39	169	2026-12-22 08:25:00+05	1	bike	1.4	91	91	10	0	completed	form	demo-1797884220000-1797909900000	\N	2026-12-22 01:17:00+05	2026-12-22 08:31:00+05
172	25	31	6	165	278	2026-12-22 16:10:00+05	1	bike	12.1	327	327	33	0	completed	ai	demo-1797908220000-1797937800000	\N	2026-12-22 07:57:00+05	2026-12-22 16:46:55.714+05
173	3	26	1	165	268	2026-12-22 20:25:00+05	2	car	23.0	1300	1300	130	0	completed	ai	demo-1797909480000-1797953100000	\N	2026-12-22 08:18:00+05	2026-12-22 21:20:17.142+05
174	17	30	5	171	254	2026-12-22 15:55:00+05	3	car	21.4	1220	1220	122	0	completed	form	demo-1797917400000-1797936900000	\N	2026-12-22 10:30:00+05	2026-12-22 16:43:51.428+05
175	1	27	2	190	271	2026-12-22 16:25:00+05	1	bike	14.3	375	375	38	0	completed	ai	demo-1797928560000-1797938700000	\N	2026-12-22 13:36:00+05	2026-12-22 17:02:38.571+05
176	12	35	10	44	180	2026-12-23 08:15:00+05	2	car	5.8	440	440	44	0	completed	form	demo-1797948060000-1797995700000	\N	2026-12-22 19:01:00+05	2026-12-23 08:34:25.714+05
177	2	27	2	132	162	2026-12-23 08:20:00+05	1	bike	9.8	276	276	28	0	completed	ai	demo-1797986760000-1797996000000	\N	2026-12-23 05:46:00+05	2026-12-23 08:54:00+05
178	13	34	9	13	170	2026-12-23 09:25:00+05	1	bike	6.4	201	201	21	0	completed	form	demo-1797989700000-1797999900000	\N	2026-12-23 06:35:00+05	2026-12-23 09:46:42.857+05
179	1	32	7	165	292	2026-12-23 15:25:00+05	2	car	18.8	1090	1090	109	0	completed	ai	demo-1798015980000-1798021500000	\N	2026-12-23 13:53:00+05	2026-12-23 16:13:17.142+05
180	15	35	10	179	271	2026-12-23 21:30:00+05	2	car	19.6	1130	1130	113	0	completed	ai	demo-1798021920000-1798043400000	\N	2026-12-23 15:32:00+05	2026-12-23 22:21:00+05
181	3	27	2	292	274	2026-12-24 07:10:00+05	1	bike	9.5	269	269	27	0	completed	form	demo-1798046460000-1798078200000	\N	2026-12-23 22:21:00+05	2026-12-24 07:39:21.428+05
182	6	\N	\N	274	207	2026-12-24 15:40:00+05	1	bike	12.9	344	\N	\N	0	cancelled	form	demo-1798054860000-1798108800000	rider	2026-12-24 00:41:00+05	2026-12-24 09:46:36.874+05
183	2	\N	\N	175	207	2026-12-25 15:55:00+05	1	car	17.8	1040	\N	\N	0	cancelled	ai	demo-1798143900000-1798196100000	rider	2026-12-25 01:25:00+05	2026-12-25 12:13:31.499+05
184	4	\N	\N	1	167	2026-12-25 09:15:00+05	3	car	38.1	2055	\N	\N	0	cancelled	form	demo-1798152600000-1798172100000	no_driver	2026-12-25 03:50:00+05	2026-12-25 09:30:00+05
185	6	\N	\N	199	165	2026-12-26 08:25:00+05	1	bike	2.8	122	\N	\N	0	cancelled	form	demo-1798209060000-1798255500000	rider	2026-12-25 19:31:00+05	2026-12-26 00:33:06.675+05
186	2	28	3	266	179	2026-12-26 07:05:00+05	1	car	5.1	405	405	41	0	completed	form	demo-1798215360000-1798250700000	\N	2026-12-25 21:16:00+05	2026-12-26 07:14:55.714+05
187	1	32	7	306	162	2026-12-26 11:20:00+05	1	car	19.0	1100	1100	110	0	completed	ai	demo-1798218120000-1798266000000	\N	2026-12-25 22:02:00+05	2026-12-26 12:09:42.857+05
188	3	\N	\N	13	165	2026-12-26 08:05:00+05	2	car	22.5	1275	\N	\N	0	cancelled	form	demo-1798249680000-1798254300000	no_driver	2026-12-26 06:48:00+05	2026-12-26 08:20:00+05
189	10	32	7	199	175	2026-12-27 08:45:00+05	2	car	9.0	600	600	60	0	completed	ai	demo-1798295940000-1798343100000	\N	2026-12-26 19:39:00+05	2026-12-27 09:11:17.142+05
190	20	30	5	171	206	2026-12-27 17:20:00+05	1	car	19.5	1125	1125	113	0	completed	ai	demo-1798327740000-1798374000000	\N	2026-12-27 04:29:00+05	2026-12-27 18:11:47.142+05
191	19	35	10	132	162	2026-12-27 08:25:00+05	2	car	9.8	640	640	64	0	completed	form	demo-1798327920000-1798341900000	\N	2026-12-27 04:32:00+05	2026-12-27 08:53:00+05
192	9	33	8	187	13	2026-12-27 16:50:00+05	2	car	18.6	1080	1080	108	0	completed	form	demo-1798347180000-1798372200000	\N	2026-12-27 09:53:00+05	2026-12-27 17:45:51.428+05
193	3	34	9	254	165	2026-12-28 07:25:00+05	1	bike	12.6	338	338	34	0	completed	ai	demo-1798414680000-1798424700000	\N	2026-12-28 04:38:00+05	2026-12-28 08:04:00+05
194	10	33	8	274	1	2026-12-28 20:35:00+05	1	car	28.9	1595	1595	160	0	completed	form	demo-1798436940000-1798472100000	\N	2026-12-28 10:49:00+05	2026-12-28 21:48:55.714+05
195	1	26	1	206	174	2026-12-29 11:15:00+05	3	car	19.4	1120	1120	112	0	completed	form	demo-1798479960000-1798524900000	\N	2026-12-28 22:46:00+05	2026-12-29 12:05:34.285+05
196	2	30	5	292	162	2026-12-29 10:20:00+05	2	car	24.7	1385	1385	139	0	completed	ai	demo-1798497000000-1798521600000	\N	2026-12-29 03:30:00+05	2026-12-29 11:12:55.714+05
197	11	32	7	162	306	2026-12-29 17:55:00+05	1	car	19.0	1100	1100	110	0	completed	form	demo-1798520160000-1798548900000	\N	2026-12-29 09:56:00+05	2026-12-29 18:47:42.857+05
198	14	33	8	165	204	2026-12-29 16:10:00+05	2	car	4.2	360	360	36	0	completed	form	demo-1798527180000-1798542600000	\N	2026-12-29 11:53:00+05	2026-12-29 16:32:00+05
199	2	34	9	171	125	2026-12-30 16:25:00+05	1	bike	7.6	228	228	23	0	completed	ai	demo-1798580160000-1798629900000	\N	2026-12-30 02:36:00+05	2026-12-30 16:50:17.142+05
200	5	32	7	167	13	2026-12-30 19:05:00+05	2	car	20.7	1185	1185	119	0	completed	ai	demo-1798593600000-1798639500000	\N	2026-12-30 06:20:00+05	2026-12-30 19:50:21.428+05
201	13	\N	\N	75	174	2027-01-01 11:00:00+05	1	bike	3.1	129	\N	\N	0	requested	form	demo-1798730492728-1798783200000	\N	2026-12-31 20:21:32.728+05	2026-12-31 20:21:32.728+05
202	1	26	1	44	177	2027-01-01 17:00:00+05	2	car	4.8	390	\N	\N	0	accepted	form	demo-1798730552728-1798804800000	\N	2026-12-31 20:22:32.728+05	2026-12-31 20:28:59.471+05
203	8	\N	\N	13	167	2027-01-01 00:15:00+05	1	bike	20.7	516	\N	\N	0	requested	ai	demo-1798730672728-1798744500000	\N	2026-12-31 20:24:32.728+05	2026-12-31 20:24:32.728+05
204	16	\N	\N	204	165	2027-01-01 13:00:00+05	2	car	4.2	360	\N	\N	0	requested	ai	demo-1798731272728-1798790400000	\N	2026-12-31 20:34:32.728+05	2026-12-31 20:34:32.728+05
205	19	\N	\N	208	34	2027-01-01 19:00:00+05	4	car	30.5	1675	\N	\N	0	requested	form	demo-1798731992728-1798812000000	\N	2026-12-31 20:46:32.728+05	2026-12-31 20:46:32.728+05
206	10	\N	\N	266	195	2027-01-01 06:00:00+05	3	car	35.7	1935	\N	\N	0	requested	ai	demo-1798732352728-1798765200000	\N	2026-12-31 20:52:32.728+05	2026-12-31 20:52:32.728+05
207	2	27	2	122	166	2027-01-01 09:30:00+05	1	bike	10.5	291	\N	\N	0	accepted	ai	demo-1798732472728-1798777800000	\N	2026-12-31 20:54:32.728+05	2026-12-31 20:55:37.402+05
208	5	\N	\N	91	162	2026-12-31 22:30:00+05	1	car	15.0	900	\N	\N	0	requested	form	demo-1798732652728-1798738200000	\N	2026-12-31 20:57:32.728+05	2026-12-31 20:57:32.728+05
\.


--
-- Data for Name: schema_migrations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.schema_migrations (version, applied_at) FROM stdin;
001_places.sql	2026-12-31 21:11:31.872733+05
002_accounts.sql	2026-12-31 21:11:31.872733+05
003_rides.sql	2026-12-31 21:11:31.872733+05
004_ai_chat.sql	2026-12-31 21:11:31.872733+05
005_vehicle_history.sql	2026-12-31 21:11:31.872733+05
006_ratings.sql	2026-12-31 21:11:31.872733+05
007_password_resets.sql	2026-12-31 21:11:31.872733+05
008_notifications.sql	2026-12-31 21:11:31.872733+05
009_offers.sql	2026-12-31 21:11:31.872733+05
010_live_map.sql	2026-12-31 21:11:31.872733+05
\.


--
-- Data for Name: sessions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sessions (id, user_id, token_hash, created_at, expires_at, push_id) FROM stdin;
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.users (id, full_name, email, phone, password_hash, role, is_active, created_at) FROM stdin;
1	Ayesha Tariq	ayesha.tariq@example.com	0300-0000001	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-02 12:00:00+05
2	Hamza Rauf	hamza.rauf@example.com	0300-0000002	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-20 17:00:00+05
3	Zainab Qureshi	zainab.qureshi@example.com	0300-0000003	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-19 11:00:00+05
4	Saad Mirza	saad.mirza@example.com	0300-0000004	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-19 20:00:00+05
5	Hira Javed	hira.javed@example.com	0300-0000005	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-11 08:00:00+05
6	Danish Iqbal	danish.iqbal@example.com	0300-0000006	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-24 17:00:00+05
7	Mahnoor Sheikh	mahnoor.sheikh@example.com	0300-0000007	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-06 09:00:00+05
8	Usama Bhatti	usama.bhatti@example.com	0300-0000008	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-17 12:00:00+05
9	Iqra Nadeem	iqra.nadeem@example.com	0300-0000009	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-05 21:00:00+05
10	Fahad Kiyani	fahad.kiyani@example.com	0300-0000010	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-26 08:00:00+05
11	Sana Waheed	sana.waheed@example.com	0300-0000011	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-16 12:00:00+05
12	Taha Rizwan	taha.rizwan@example.com	0300-0000012	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-14 22:00:00+05
13	Laiba Akhtar	laiba.akhtar@example.com	0300-0000013	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-05 19:00:00+05
14	Omer Farid	omer.farid@example.com	0300-0000014	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-12 12:00:00+05
15	Maryam Siddiqui	maryam.siddiqui@example.com	0300-0000015	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-04 12:00:00+05
16	Junaid Awan	junaid.awan@example.com	0300-0000016	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-20 20:00:00+05
17	Nimra Yousaf	nimra.yousaf@example.com	0300-0000017	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-11 21:00:00+05
18	Haris Mughal	haris.mughal@example.com	0300-0000018	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-23 08:00:00+05
19	Areeba Latif	areeba.latif@example.com	0300-0000019	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-09 19:00:00+05
20	Shayan Butt	shayan.butt@example.com	0300-0000020	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-16 13:00:00+05
21	Komal Zafar	komal.zafar@example.com	0300-0000021	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-03 18:00:00+05
22	Waleed Anjum	waleed.anjum@example.com	0300-0000022	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-22 13:00:00+05
23	Rabia Hanif	rabia.hanif@example.com	0300-0000023	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-26 22:00:00+05
24	Talha Sohail	talha.sohail@example.com	0300-0000024	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-10-17 22:00:00+05
25	Eman Rashid	eman.rashid@example.com	0300-0000025	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	rider	t	2026-09-11 12:00:00+05
26	Kashif Gill	kashif.gill@example.com	0300-0000051	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-30 10:00:00+05
27	Naveed Lodhi	naveed.lodhi@example.com	0300-0000052	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-03 17:00:00+05
28	Rizwan Satti	rizwan.satti@example.com	0300-0000053	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-09 19:00:00+05
29	Asif Gondal	asif.gondal@example.com	0300-0000054	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-24 14:00:00+05
30	Imtiaz Raja	imtiaz.raja@example.com	0300-0000055	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-29 19:00:00+05
31	Zubair Khattak	zubair.khattak@example.com	0300-0000056	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-15 16:00:00+05
32	Waqas Haider	waqas.haider@example.com	0300-0000057	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-20 22:00:00+05
33	Faisal Janjua	faisal.janjua@example.com	0300-0000058	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-10-07 08:00:00+05
34	Adeel Minhas	adeel.minhas@example.com	0300-0000059	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-10-17 09:00:00+05
35	Sajid Kayani	sajid.kayani@example.com	0300-0000060	scrypt$32768$8$3$9l4FB87Ixfzrt9DLQoKDSw==$fEupEoYBcafDBCaL9FwkrKz2GjzhAQlRTs5rmyvkDWE=	driver	t	2026-09-04 21:00:00+05
\.


--
-- Data for Name: vehicles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.vehicles (id, driver_id, type, model, color, plate, seats, is_current) FROM stdin;
1	26	car	Suzuki Alto	White	ISB-1001	4	t
2	27	bike	Honda CD 70	Red	ISB-1002	1	t
3	28	car	Toyota Corolla	Silver	ISB-1003	4	t
4	29	car	Suzuki Cultus	Grey	ISB-1004	4	t
5	30	car	Honda City	Black	ISB-1005	4	t
6	31	bike	Yamaha YBR 125	Black	ISB-1006	1	t
7	32	car	Suzuki Wagon R	Blue	ISB-1007	4	t
8	33	car	KIA Picanto	White	ISB-1008	3	t
9	34	bike	Honda CG 125	Black	ISB-1009	1	t
10	35	car	Toyota Yaris	White	ISB-1010	4	t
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

SELECT pg_catalog.setval('public.locations_id_seq', 395, true);


--
-- Name: offers_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.offers_id_seq', 9, true);


--
-- Name: password_resets_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.password_resets_id_seq', 1, false);


--
-- Name: ride_events_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.ride_events_id_seq', 738, true);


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
-- Name: driver_positions driver_positions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.driver_positions
    ADD CONSTRAINT driver_positions_pkey PRIMARY KEY (driver_id);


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
-- Name: offers offers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.offers
    ADD CONSTRAINT offers_pkey PRIMARY KEY (id);


--
-- Name: password_resets password_resets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.password_resets
    ADD CONSTRAINT password_resets_pkey PRIMARY KEY (id);


--
-- Name: ratings ratings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ratings
    ADD CONSTRAINT ratings_pkey PRIMARY KEY (ride_id, rated_by);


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
-- Name: vehicles vehicles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.vehicles
    ADD CONSTRAINT vehicles_pkey PRIMARY KEY (id);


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
-- Name: offers_by_driver; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX offers_by_driver ON public.offers USING btree (driver_id, pickup_at);


--
-- Name: offers_open; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX offers_open ON public.offers USING btree (pickup_at) WHERE (withdrawn_at IS NULL);


--
-- Name: password_resets_by_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX password_resets_by_user ON public.password_resets USING btree (user_id, id);


--
-- Name: ratings_by_rated_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX ratings_by_rated_user ON public.ratings USING btree (rated_user);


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
-- Name: sessions_by_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX sessions_by_user ON public.sessions USING btree (user_id);


--
-- Name: sessions_one_per_phone; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX sessions_one_per_phone ON public.sessions USING btree (push_id);


--
-- Name: vehicles_by_driver; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX vehicles_by_driver ON public.vehicles USING btree (driver_id);


--
-- Name: vehicles_one_current; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX vehicles_one_current ON public.vehicles USING btree (driver_id) WHERE is_current;


--
-- Name: vehicles_plate_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX vehicles_plate_unique ON public.vehicles USING btree (plate) WHERE is_current;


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
-- Name: driver_positions driver_positions_driver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.driver_positions
    ADD CONSTRAINT driver_positions_driver_id_fkey FOREIGN KEY (driver_id) REFERENCES public.users(id) ON DELETE CASCADE;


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
-- Name: offers offers_driver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.offers
    ADD CONSTRAINT offers_driver_id_fkey FOREIGN KEY (driver_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: offers offers_dropoff_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.offers
    ADD CONSTRAINT offers_dropoff_id_fkey FOREIGN KEY (dropoff_id) REFERENCES public.locations(id);


--
-- Name: offers offers_pickup_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.offers
    ADD CONSTRAINT offers_pickup_id_fkey FOREIGN KEY (pickup_id) REFERENCES public.locations(id);


--
-- Name: password_resets password_resets_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.password_resets
    ADD CONSTRAINT password_resets_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: ratings ratings_rated_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ratings
    ADD CONSTRAINT ratings_rated_by_fkey FOREIGN KEY (rated_by) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: ratings ratings_rated_user_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ratings
    ADD CONSTRAINT ratings_rated_user_fkey FOREIGN KEY (rated_user) REFERENCES public.users(id) ON DELETE CASCADE;


--
-- Name: ratings ratings_ride_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ratings
    ADD CONSTRAINT ratings_ride_id_fkey FOREIGN KEY (ride_id) REFERENCES public.rides(id) ON DELETE CASCADE;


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

\unrestrict 7EJlOldQbkbnPZXBg9NpucNyC9phqcvoTgTDaJdbcfVkFfdCMee9dqD5uwAuRta

