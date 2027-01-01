import '../models/study_models.dart';

class MuModuleTemplate {
  final String moduleName;
  final List<String> topics;

  const MuModuleTemplate({
    required this.moduleName,
    required this.topics,
  });
}

class MuCourseTemplate {
  final int semester;
  final String code;
  final String name;
  final List<MuModuleTemplate> modules;

  const MuCourseTemplate({
    required this.semester,
    required this.code,
    required this.name,
    required this.modules,
  });
}

class MuSyllabusSeed {
  static const List<MuCourseTemplate> allCourses = [
    // ==================== SEMESTER 1 (MU NEP-2020) ====================
    MuCourseTemplate(
      semester: 1,
      code: 'BSC101',
      name: 'Applied Mathematics-I',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Complex Numbers',
          topics: [
            'Review of complex numbers - Cartesian, polar, and exponential forms',
            'De Moivre\'s theorem (statement and applications)',
            'Expansion of sin^n(θ) and cos^n(θ) in multiples of θ',
            'Expansion of sin(nθ) and cos(nθ) in powers of sin(θ) and cos(θ)',
            'Powers and roots of complex numbers',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Hyperbolic Functions & Logarithm',
          topics: [
            'Circular functions of complex numbers and hyperbolic functions',
            'Inverse circular and inverse hyperbolic functions',
            'Separation of real and imaginary parts of all types of functions',
            'Logarithmic functions of complex numbers - real and imaginary parts',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Partial Differentiation',
          topics: [
            'Partial derivatives of first and higher order (2 and 3 variables)',
            'Total differentiation and composite functions (chain rule)',
            'Homogeneous functions and Euler\'s theorem (with deductions)',
            'Successive differentiation and Leibnitz\'s theorem (verify in PDF)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Applications of Partial Differentiation',
          topics: [
            'Maxima and minima of functions of two variables',
            'Lagrange\'s method of undetermined multipliers',
            'Jacobians - definition and basic properties (verify in PDF)',
            'Taylor\'s and Maclaurin\'s series expansion (self-learning)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Matrices',
          topics: [
            'Rank of a matrix - Echelon form and Normal (Canonical) form',
            'PAQ form and inverse by elementary transformations',
            'Homogeneous and non-homogeneous linear equations (consistency)',
            'Linear dependence and independence of vectors',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Numerical Solutions of Equations',
          topics: [
            'Bisection method and Regula-Falsi (False Position) method',
            'Newton-Raphson method',
            'Gauss-Jacobi iteration method',
            'Gauss-Seidel iteration method',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'BSC102',
      name: 'Engineering Physics',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Quantum Physics',
          topics: [
            'De Broglie hypothesis, matter waves, and wave packet',
            'Phase velocity and group velocity',
            'Heisenberg\'s uncertainty principle and applications',
            'Wave function and its physical significance',
            'Schrödinger\'s time-dependent and time-independent wave equations',
            'Particle in a 1D infinite potential well and tunneling',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Crystallography',
          topics: [
            'Space lattice, unit cell, lattice parameters, and Bravais lattices',
            'Cubic systems - SC, BCC, FCC (coordination no., radius, APF)',
            'Miller indices and crystal planes/directions',
            'Interplanar spacing (d_hkl)',
            'Bragg\'s law and X-ray diffraction',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Interference & Diffraction',
          topics: [
            'Interference in thin films of uniform thickness',
            'Wedge-shaped thin film',
            'Newton\'s rings and anti-reflection coatings',
            'Fraunhofer diffraction at a single slit',
            'Diffraction grating and resolving power (verify in PDF)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Lasers & Fibre Optics',
          topics: [
            'Spontaneous emission, stimulated emission, and absorption',
            'Einstein\'s A and B coefficients',
            'Population inversion, pumping mechanisms, and metastable state',
            'He-Ne laser, Nd:YAG laser, and semiconductor laser',
            'Optical fibre - TIR, acceptance angle, numerical aperture (NA)',
            'Step-index and graded-index fibres, losses, and applications',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Superconductors & Supercapacitors',
          topics: [
            'Superconductivity, critical temperature, and Meissner effect',
            'Type-I and Type-II superconductors',
            'High-temperature superconductors and applications (Maglev, SQUID)',
            'Supercapacitors - principle, types, construction, and applications',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Acoustics, Ultrasonics or Materials',
          topics: [
            'Reverberation, Sabine\'s formula, and acoustic design (if included)',
            'Production, detection, and applications of ultrasonics',
            'Liquid crystals or smart materials (verify in college PDF)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'BSC103',
      name: 'Engineering Chemistry',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Atomic and Molecular Structure',
          topics: [
            'MOT - bonding, antibonding, and non-bonding orbitals',
            'Energy level diagrams of H2, He2, N2, O2, and F2',
            'Bond order, bond stability, and magnetic properties',
            'Introduction to band theory of solids and aromaticity (Hückel\'s rule)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Water',
          topics: [
            'Hardness - temporary, permanent, units, and EDTA numericals',
            'Softening methods - Zeolite (Permutit) and Ion-Exchange process',
            'Boiler troubles - scale, sludge, priming, foaming, embrittlement',
            'Membrane filtration - Reverse Osmosis (RO) and ultrafiltration',
            'BOD and COD - definitions, significance, and numericals',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Polymers',
          topics: [
            'Classification and polymerization (addition and condensation)',
            'Molecular weight (number average, weight average) and numericals',
            'Thermoplastic vs. thermosetting plastics and compounding',
            'Vulcanization of rubber',
            'PVC, PMMA, Bakelite, PTFE (Teflon), Buna-S, and Buna-N',
            'Biodegradable and conducting polymers',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Lubricants',
          topics: [
            'Functions and classification - liquid, semi-solid, solid',
            'Mechanisms - thick film, thin film, and extreme pressure',
            'Viscosity, viscosity index, flash & fire point, cloud & pour point',
            'Acid value, saponification value, and iodine value',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Corrosion',
          topics: [
            'Dry (chemical) and wet (electrochemical) corrosion mechanisms',
            'Galvanic, pitting, crevice, waterline, concentration cell, stress',
            'Factors affecting corrosion rate',
            'Cathodic protection, galvanizing, tinning, anodizing, inhibitors',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Fuels & Combustion (or Phase Rule)',
          topics: [
            'Calorific value (HCV and LCV), Dulong\'s formula, and numericals',
            'Proximate and ultimate analysis of coal',
            'Liquid/gaseous fuels, knocking, octane/cetane number, biodiesel',
            'Gibbs phase rule - water system & Pb-Ag system (verify in PDF)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'ESC101',
      name: 'Engineering Mechanics',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: System of Coplanar Forces',
          topics: [
            'Resolution and composition of forces',
            'Resultant of concurrent, parallel, and general force systems',
            'Moment of a force, Varignon\'s theorem, and couples',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Equilibrium of Rigid Bodies',
          topics: [
            'Free Body Diagrams (FBD) and equations of equilibrium',
            'Lami\'s theorem',
            'Types of supports, beams, and loads',
            'Support reactions for 2D rigid bodies',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Friction',
          topics: [
            'Laws of dry (Coulomb) friction',
            'Angle of friction, angle of repose, and cone of friction',
            'Equilibrium of blocks on horizontal and inclined planes',
            'Wedge friction and ladder friction',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Centroid & Analysis of Trusses',
          topics: [
            'Centroid of standard plane figures and composite laminas',
            'Pin-jointed plane trusses - assumptions and zero-force members',
            'Method of joints',
            'Method of sections',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Kinematics of Particles & Rigid Bodies',
          topics: [
            'Rectilinear motion, gravity, variable acceleration, motion curves',
            'Curvilinear motion - rectangular and normal-tangential components',
            'Projectile motion',
            'General plane motion and Instantaneous Centre of Rotation (ICR)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Kinetics of Particles',
          topics: [
            'Newton\'s second law and D\'Alembert\'s principle (connected bodies)',
            'Work-Energy principle',
            'Impulse-Momentum principle',
            'Direct central impact and coefficient of restitution',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'ESC102',
      name: 'Basic Electrical & Electronics Engineering',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: DC Circuits',
          topics: [
            'Ohm\'s law, KCL, and KVL',
            'Mesh analysis and nodal analysis',
            'Source transformation and star-delta transformation',
            'Superposition, Thevenin\'s, Norton\'s, and Maximum Power Transfer',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Single-Phase AC Circuits',
          topics: [
            'RMS value, average value, form factor, and peak factor',
            'Phasor representation and pure R, L, C circuits',
            'Series and parallel RL, RC, and RLC circuits',
            'Resonance, bandwidth, and Q-factor',
            'Active, reactive, and apparent power; power factor',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Three-Phase AC Circuits',
          topics: [
            'Star and delta connections',
            'Line and phase voltage/current relationships',
            'Balanced three-phase circuit calculations',
            'Three-phase power measurement - two-wattmeter method',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Single-Phase Transformers',
          topics: [
            'Construction, working principle, and EMF equation',
            'Ideal vs. practical transformer and transformation ratio',
            'Equivalent circuit, losses, and efficiency',
            'Open-circuit (OC) and short-circuit (SC) tests',
            'Voltage regulation and all-day efficiency',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Electrical Machines',
          topics: [
            'DC generator & motor - construction, principle, EMF & torque eqns',
            'Types of DC machines and starters',
            'Basics of three-phase induction motor and synchronous machines',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Installations & Basic Electronics',
          topics: [
            'Switchgear - fuse, MCB, MCCB, ELCB, and RCCB',
            'Earthing, cables, batteries, and household energy calculations',
            'p-n diode, half/full-wave rectifiers, Zener regulator, BJT basics',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'VSEC102',
      name: 'C Programming',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Fundamentals of C Programming',
          topics: [
            'Algorithms, flowcharts, and pseudocode',
            'Tokens, keywords, identifiers, constants, variables, data types',
            'Operators, precedence, associativity, and type conversion',
            'Formatted & unformatted I/O (printf, scanf, getchar, putchar)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Control Structures',
          topics: [
            'Branching - if, if-else, nested if, else-if, switch, ternary',
            'Loops - for, while, do-while, and nested loops',
            'Jump statements - break, continue, and goto',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Functions',
          topics: [
            'Library vs. user-defined functions, prototypes, definition, calling',
            'Parameter passing - call by value and call by reference',
            'Storage classes - auto, static, extern, and register',
            'Recursion',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Arrays and Strings',
          topics: [
            '1D and 2D arrays - initialization, operations, passing to functions',
            'Basic searching and sorting algorithms',
            'Strings and functions (strlen, strcpy, strcmp, strcat)',
            'Array of strings',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Pointers',
          topics: [
            'Pointer declaration, initialization, dereferencing, arithmetic',
            'Pointers with arrays and pointers with functions',
            'Pointer to pointer',
            'Dynamic memory allocation (malloc, calloc, realloc, free)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Structures, Unions and File Handling',
          topics: [
            'Structures, array of structures, and nested structures',
            'Passing structures to functions',
            'Unions vs. structures, typedef, and enum',
            'File handling basics (fopen, fclose, fprintf, fscanf, modes)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'VSEC101',
      name: 'Engineering Workshop-I',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Fitting',
          topics: [
            'Fitting tools, marking, and measuring',
            'Sawing, filing, drilling, and tapping operations',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Welding',
          topics: [
            'Arc and gas welding basics',
            'Types of welded joints and safety precautions',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Plumbing',
          topics: [
            'Pipe fitting tools, threading, and cutting',
            'Pipe joints, valves, and simple layouts',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Turning / Machine Shop',
          topics: [
            'Lathe parts and safety',
            'Facing, plain turning, step turning, chamfering, taper turning',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Basic Electronics / PC Hardware',
          topics: [
            'Hardware identification & assembly (or soldering and PCB prep)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'AEC101',
      name: 'Professional Communication & Ethics',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Fundamentals of Communication',
          topics: [
            'Communication process, elements, and cycle',
            'Verbal and non-verbal communication',
            'Directions/levels of communication',
            'Barriers to communication and remedies',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Listening and Speaking Skills',
          topics: [
            'Active vs. passive listening and barriers',
            'Public speaking and presentation skills',
            'Group discussion basics, tone, and intonation',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Reading and Comprehension',
          topics: [
            'Skimming, scanning, and SQ3R reading techniques',
            'Vocabulary - synonyms, antonyms, idioms, technical terms',
            'Summarizing and précis writing',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Grammar & Mechanics of Writing',
          topics: [
            'Parts of speech, tenses, and subject-verb agreement',
            'Active/passive voice and direct/indirect speech',
            'Punctuation and common grammatical errors',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Technical and Business Writing',
          topics: [
            'Formal letters - application, inquiry, complaint, and order',
            'Email etiquette, memos, notices, agenda, minutes of meeting',
            'Short technical report writing',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Ethics & Interpersonal Skills',
          topics: [
            'Professional ethics and workplace etiquette',
            'Teamwork, conflict resolution, and emotional intelligence',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'CC101',
      name: 'Induction cum Universal Human Values',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Participation & Activity Track',
          topics: [
            'Sports / Yoga / Health / Cultural / NSS / Social Service',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Universal Human Values (Optional)',
          topics: [
            'Self-exploration, harmony in self, family, society & nature',
          ],
        ),
      ],
    ),

    // ==================== SEMESTER 2 (MU NEP-2020) ====================
    MuCourseTemplate(
      semester: 2,
      code: 'BSC201',
      name: 'Applied Mathematics-II',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: First Order Differential Equations',
          topics: [
            'Exact differential equations',
            'Equations reducible to exact form using integrating factors',
            'Linear differential equations (review)',
            'Equations reducible to linear form',
            'Bernoulli\'s equation',
            'Applications to electrical and mechanical problems (self-learning)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Higher Order Linear DEs',
          topics: [
            'CF and PI for f(D)y = X (e^ax, sin/cos(ax+b), x^m, e^ax*V)',
            'Method of variation of parameters',
            'Cauchy\'s homogeneous linear DE (self-learning)',
            'Legendre\'s linear DE (self-learning)',
            'Applications of higher-order DEs (self-learning)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Beta, Gamma Function & DUIS',
          topics: [
            'Beta function and its properties',
            'Gamma function and its properties',
            'Differentiation under integral sign (DUIS) with constant limits',
            'Rectification of curves - Cartesian, polar, parametric (self-learning)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Multiple Integration-I',
          topics: [
            'Double integration - evaluation (Cartesian and polar)',
            'Change the order of integration (no evaluation)',
            'Evaluation by changing to polar coordinates',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Multiple Integration-II',
          topics: [
            'Triple integration (Cartesian, cylindrical, spherical polar)',
            'Application of double integrals - area and mass',
            'Application of triple integrals - volume (self-learning)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Numerical ODEs & Integration',
          topics: [
            'Euler\'s method',
            'Modified Euler\'s method',
            'Runge-Kutta 4th order method',
            'Trapezoidal rule (without proof)',
            'Simpson\'s 1/3rd rule (without proof)',
            'Simpson\'s 3/8th rule (without proof)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'BSC2021',
      name: 'Physics for Emerging Fields',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Solar Energy',
          topics: [
            'Solar-to-electricity conversion',
            'Photovoltaic effect and solar cell working',
            'Types of solar cells',
            'Series and parallel connections',
            'Applications',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Optical Imaging',
          topics: [
            'CCD and CMOS sensors - construction and working',
            'Monochrome and colour image formation',
            'Chromaticity diagram and coordinates',
            'Colour measurement and matching',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: MEMS',
          topics: [
            'Overview and intrinsic characteristics',
            'Microsensors and microactuators',
            'Materials - silicon, polymer, metal',
            'Packaging and encapsulation',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Fuel Cell',
          topics: [
            'Introduction and classification',
            'Alkaline fuel cell - construction and working',
            'Molten Carbonate fuel cell - construction and working',
            'PEM fuel cell - construction and working',
            'Solid Oxide fuel cell - construction and working',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Energy Harvesting',
          topics: [
            'Piezoelectric effect, materials, and models',
            'Piezoelectric electricity generator',
            'Energy harvesting applications',
            'Human power',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Nanocomputing',
          topics: [
            'Introduction to nanocomputers',
            'Building blocks of nanocomputing',
            'DNA computing',
            'Carbon nanotubes and nanowires',
            'Chemically Assembled Electronic Nanotechnology (CAEN)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'BSC2022',
      name: 'Semiconductor Physics',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Basics of Semiconductors',
          topics: [
            'Types of semiconductors',
            'Carrier concentration & Fermi level in intrinsic semiconductors',
            'Extrinsic semiconductors - Fermi level vs temp & doping',
            'Conductivity equation with current flow',
            'Hall Effect and Hall voltage calculation',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Junction Diode',
          topics: [
            'Formation of p-n junction',
            'Barrier potential calculation',
            'Diode equation',
            'Forward and reverse bias',
            'I-V characteristics curve',
            'Light Emitting Diode (LED) and its working',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Important Diodes',
          topics: [
            'Photodiode - working and applications',
            'Solar cell - working and applications',
            'Zener diode - working and applications',
            'Varactor diode - working and applications',
            'Gunn diode - working and applications',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Bipolar Junction Transistors (BJT)',
          topics: [
            'BJT structure',
            'Modes of operation',
            'Common Base (CB) I-V characteristics',
            'Common Emitter (CE) I-V characteristics',
            'Current gain',
            'BJT as a switch',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Field Effect Transistors (FET)',
          topics: [
            'FET types (JFET, MOSFET)',
            'Structure and operation',
            'MOSFET enhancement and depletion modes',
            'Threshold voltage',
            'MOSFET as a switch',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Nanotechnology',
          topics: [
            'Introduction to nanotechnology',
            'Optical, electrical, structural, and mechanical properties',
            'Surface-to-volume ratio importance',
            'Bonding in solids (van der Waals interactions)',
            'Lithography',
            'Single Electron Transfer (SET)',
            'Spin valves',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'BSC2023',
      name: 'Physics of Measurements and Sensors',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Introduction',
          topics: [
            'Sources of error (static, environmental, characteristic, dynamic)',
            'Statistical treatment - sample mean and standard deviation',
            'Population mean and standard deviation',
            'Principle of least squares',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Measurements by Light - Wave Interference',
          topics: [
            'Significance of monochromatic light',
            'Interferometry for flatness testing',
            'Surface contour test',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Transducers',
          topics: [
            'Solid-state, optical, and piezoelectric transducers',
            'Resistive transducers (potentiometer, strain gauges, RTDs)',
            'Inductive transducers (LVDT)',
            'Optical measurement systems (thermal photodetectors)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Solid State Sensors',
          topics: [
            'Hall Effect and Hall voltage measurement',
            'Piezoelectric effect as an ultrasonic source',
            'Flow measurements',
            'Ultrasonic distance meter',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Temperature and Its Measurements',
          topics: [
            'Calibration of PT-100 for temperature measurement (confirm PDF)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Nanotechnology',
          topics: [
            'Optical, electrical, structural, and mechanical properties',
            'Surface-to-volume ratio',
            'van der Waals bonding',
            'Characterization techniques - SEM, TEM, AFM',
            'Sensing toxic gases',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'BSC2031',
      name: 'Engineering Materials',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Alloys',
          topics: [
            'Ferrous alloys - plain-carbon, heat/shock resisting, stainless steels',
            'Effect of alloying elements (Ni, Cr, Co, Mn, Mo, W, V)',
            'Aluminium alloys - Duralumin, Magnalium',
            'Copper alloys - Brass (Dutch metal, German silver), Bronze',
            'Lead alloys - Wood\'s metal, Tinman\'s solder',
            'Numericals on composition, density, and weight',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Ceramics',
          topics: [
            'Ceramics - definition, types, properties, uses',
            'Glass - definition, properties, types, uses',
            'Natural and artificial abrasives',
            'Optical fibres - system components, advantages, glass applications',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Composites',
          topics: [
            'Fibre-reinforced composites',
            'Layered composites (laminates)',
            'Particulate composites',
            'Bio-composites - definition, classification, applications',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Plastics and Elastomers',
          topics: [
            'Thermoplastic and thermosetting plastics',
            'Compounding of plastics (confirm sub-topics in PDF)',
            'Commercial plastics - PMMA, PTFE (prep, properties, uses)',
            'Elastomers - Polyurethane & Silicone rubber (prep, properties, uses)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Advanced Polymers',
          topics: [
            'Conducting polymers',
            'Bio-polymers',
            'Liquid crystal polymers',
            'Intelligent (smart) polymers',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Nano Materials',
          topics: [
            'Definition, types of nanostructured materials, applications',
            'Graphene - properties and uses',
            'Carbon Nanotubes (SWCNTs and MWCNTs) - properties and uses',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'BSC2032',
      name: 'Environmental Chemistry & Non-Conventional Energy Sources',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Air Pollution & Atmospheric Chemistry',
          topics: [
            'Measurement and control of SOx, NOx, CO, hydrocarbons',
            'Automotive emission controls and catalytic converters',
            'Acid rain (confirm Part A sub-topics in PDF)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Water & Waste Water Treatment',
          topics: [
            'Primary, secondary (activated sludge), tertiary treatment',
            'BOD and COD relevance and numericals',
            'pH and hardness numericals (confirm Parts A-D in PDF)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Solid and Hazardous Waste Management',
          topics: [
            'Physical control - sedimentation, adsorption, ion exchange, ED, RO',
            'Chemical control - neutralization, precipitation, redox, biological',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Intro to Non-Conventional Energy',
          topics: [
            'Need for non-conventional energy sources',
            'Hydro, solar, wind, biomass, tidal, geothermal - limits',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Non-Conventional Energy Sources',
          topics: [
            'Uses of biomass - direct heat and indirect biofuel (confirm PDF)',
            'Hydrogen fuel cell',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Sustainable Practices',
          topics: [
            'Available energy resources',
            'Global consumption practices',
            'Natural resource management and environmental ethics',
            'Responsible consumption',
            'Introduction to energy audit',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'BSC2033',
      name: 'Introduction to Computational Chemistry',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Intro to Computational Chemistry',
          topics: [
            'Definition, scope, and importance',
            'Computational investigations',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Tools',
          topics: [
            'Molecular mechanics',
            'Ab initio methods',
            'Semi-empirical methods',
            'Density Functional Theory (DFT)',
            'Molecular dynamics',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Basics of Quantum Mechanics',
          topics: [
            'Particles, waves, and quantization',
            'Schrödinger equation',
            'Particle in a box',
            'Hydrogen atom',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Molecular Mechanics',
          topics: [
            'Force fields',
            'Potential energy surfaces and modeling',
            'Predicting molecular properties',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Molecular Structure & Bonding',
          topics: [
            'Atomic and molecular orbitals',
            'Valence Bond Theory (VBT)',
            'Molecular Orbital Theory (MOT)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Computational Quantum Methods',
          topics: [
            'Hartree-Fock method',
            'Basis sets and their importance',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'ESC201',
      name: 'Engineering Graphics',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Introduction to Engineering Drawing',
          topics: [
            'Significance, line types, and IS dimensioning',
            'Plain and diagonal scales',
            'Engineering curves - cycloid, involutes, helix on cylinder only',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Projections of Points, Lines & Planes',
          topics: [
            'Projection of points (confirm exact wording in PDF)',
            'Projection of lines inclined to reference planes',
            'Planes inclined to both planes (exclude composite planes)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Projections of Solids',
          topics: [
            'Axis inclined to one and both reference planes (prism to cone)',
            'Change of position or auxiliary plane method',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Sections of Solids & Development',
          topics: [
            'Sections of prism, pyramid, cylinder, cone (flat section plane)',
            'Development of lateral surface of prism & pyramid (lab/TW only)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Orthographic Projections',
          topics: [
            'Types of section and representation',
            'First-angle projection views including sectional views',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Isometric Views',
          topics: [
            'Isometric projection vs. isometric views',
            'Conversion of orthographic to isometric views (excluding sphere)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'VSEC201',
      name: 'Engineering Workshop-II',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Carpentry (Compulsory)',
          topics: [
            'Carpentry tools',
            'Wood joints',
            'Wood turning',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Basic Electrical Workshop (Compulsory)',
          topics: [
            '1-phase and 3-phase wiring',
            'Fuse, MCB, and ELCB',
            'Electrical safety',
            'PCB etching, drilling, and soldering',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Masonry (Elective - any 1 of 3-5)',
          topics: [
            'Tools and mortar',
            'Brick/block bonds and plastering',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Sheet Metal & Brazing (Elective)',
          topics: [
            'Cutting and bending',
            'Spot welding',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Forging / Smithy (Elective)',
          topics: [
            'Forging and smithy operations',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'VSEC202',
      name: 'Python Programming',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Introduction to Python',
          topics: [
            'Variables, data types, operators, and I/O',
            'List, tuple, set, and dictionary',
            'Syntax transition from C to Python',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Control Flow & Functions',
          topics: [
            'if, else, elif statements',
            'for and while loops',
            'Defining functions, parameters, return values, scope, lifetime',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: File Handling, Packaging & Debugging',
          topics: [
            'Reading and writing files',
            'Exception handling',
            'Packages, modules, and executables',
            'Syntax errors, runtime errors, and scientific debugging',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: OOP in Python',
          topics: [
            'Classes and objects',
            'Encapsulation, inheritance, and polymorphism',
            'Attributes, methods, constructor, and destructor',
            'Single, multiple, and multilevel inheritance',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Advanced Python Concepts',
          topics: [
            'Regular expressions and pattern matching',
            'Tkinter GUI conversion utilities (lab; confirm remaining in PDF)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Python Libraries',
          topics: [
            'NumPy (numerical computing)',
            'Pandas (data manipulation)',
            'Matplotlib (data visualization)',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'IKS201',
      name: 'Indian Knowledge System',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Introduction to IKS',
          topics: [
            'Scope of IKS',
            'Ancient vs. modern India',
            'Bhartiya education - Gurukul vs. modern system',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Scientific Thoughts in Ancient India',
          topics: [
            'Science, technology, astronomy, and mathematics',
            'Life sciences and Ayurveda',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Arts & Culture',
          topics: [
            'Architecture - forts, paintings, sculpture, temples',
            'Performing arts - music, dance, Natyakala, folk arts',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Good Governance',
          topics: [
            'Indian religions and moral/ethical governance',
            'Vasudhaiva Kutumbakam',
            'Ramayana and Mahabharat',
            'Arthashastra and Kautilyan State',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Indian Scholars & Nobel Laureates',
          topics: [
            'Baudhayan, Aryabhatta, Brahmagupta, Bhaskaracharya, Varahamihira, Nagarjuna, Sushruta, Kanada, Charak',
            'Tagore, C.V. Raman, Khorana, Mother Teresa, Chandrasekhar, Amartya Sen, V.S. Naipaul, V. Ramakrishnan, Kailash Satyarthi, Abhijit Banerjee',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Sustainable Practices',
          topics: [
            'Agriculture, waste, water, and forest conservation',
            'Urban planning and biodiversity',
            'Yoga, pranayama, and meditation',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'PCC2011',
      name: 'Data Structure',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Introduction',
          topics: [
            'Data Structures introduction and ADT concept',
            'Linear vs. nonlinear and static vs. dynamic types',
            'Basic operations',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Stack',
          topics: [
            'Stack as an ADT and operations',
            'Array implementation',
            'Multiple stacks',
            'Arithmetic expression evaluation',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Queue',
          topics: [
            'Queue ADT and operations',
            'Array implementation',
            'Circular, priority, double-ended, and multiple queues',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Linked List',
          topics: [
            'Linked list vs. array',
            'Singly, doubly, and circular linked lists',
            'Insert, delete, update, and copy operations',
            'Stack and queue via linked list',
            'Reversing a singly linked list',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Tree',
          topics: [
            'Tree terminologies',
            'Binary Tree - representation, types, and traversals',
            'Binary Search Tree - insert, delete, and search',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Applications of Data Structures',
          topics: [
            'Stacks - Infix/Prefix/Postfix, reversal, parentheses checker',
            'Trees - expression tree and Huffman encoding',
          ],
        ),
      ],
    ),

    // ---- Other Branch Core Courses (PCC2012 - PCC2017) ----
    MuCourseTemplate(
      semester: 2,
      code: 'PCC2012',
      name: 'Elements of Civil Engineering',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'PCC2013',
      name: 'Elements of Biomedical Engineering',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'PCC2014',
      name: 'Digital Electronics',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'PCC2015',
      name: 'Introduction to Chemical Engineering',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'PCC2016',
      name: 'Elements of Telecommunication',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 2,
      code: 'PCC2017',
      name: 'Elements of Electrical Systems',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6 (Edit title)',
          topics: ['Add topics from your branch syllabus'],
        ),
      ],
    ),
  ];

  static MuCourseTemplate? findByCode(String rawCode) {
    final normalized = rawCode.trim().toUpperCase().replaceAll(' ', '');
    if (normalized.isEmpty) return null;
    for (final course in allCourses) {
      if (course.code.toUpperCase() == normalized) {
        return course;
      }
    }
    return null;
  }

  static List<MuCourseTemplate> coursesForSemester(int semester) {
    final result = <MuCourseTemplate>[];
    for (final course in allCourses) {
      if (course.semester == semester) {
        result.add(course);
      }
    }
    return result;
  }

  static List<SyllabusItem> toSyllabusItems(
    MuCourseTemplate course, {
    int? targetSemester,
  }) {
    final sem = targetSemester ?? course.semester;
    final items = <SyllabusItem>[];
    for (final mod in course.modules) {
      for (final topic in mod.topics) {
        items.add(
          SyllabusItem(
            semester: sem,
            subjectCode: course.code,
            subjectName: course.name,
            moduleName: mod.moduleName,
            topicTitle: topic,
            isCompleted: false,
            isPyq: false,
          ),
        );
      }
    }
    return items;
  }
}
