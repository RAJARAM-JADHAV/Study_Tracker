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
            'Expansion of sin(nθ) & cos(nθ) in multiples and powers',
            'Powers and roots of a complex number',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Hyperbolic Functions & Logarithms',
          topics: [
            'Circular, hyperbolic & inverse hyperbolic functions',
            'Separation of real and imaginary parts',
            'Logarithm of complex numbers',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Partial Differentiation',
          topics: [
            'First & higher order partial derivatives',
            'Differentiation of composite functions',
            'Euler\'s theorem on homogeneous functions',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Applications & Successive Differentiation',
          topics: [
            'Maxima and minima of two variables',
            'nth derivative of standard functions',
            'Leibnitz\'s theorem',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Matrices',
          topics: [
            'Hermitian, skew-Hermitian, unitary & orthogonal matrices',
            'Rank using Echelon, normal & PAQ form (3x3)',
            'Homogeneous & non-homogeneous linear equations',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Numerical Methods',
          topics: [
            'Newton-Raphson & Regula-Falsi methods',
            'Gauss-Jacobi & Gauss-Seidel iteration methods',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'BSC102',
      name: 'Applied Physics',
      modules: [
        MuModuleTemplate(
          moduleName: 'Module 1: Quantum Physics',
          topics: [
            'de Broglie wavelength & numericals',
            'Heisenberg uncertainty principle',
            'Schrödinger time-independent wave equation',
            'Particle in a 1D rigid box',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Crystallography',
          topics: [
            'Unit cell, atoms per unit cell & packing factor',
            'Miller indices & crystal planes',
            'Bragg\'s law & numericals',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Semiconductor Physics',
          topics: [
            'Fermi level & P-N junction diagrams',
            'Hall voltage & Hall coefficient',
            'Solar cell & LED working',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Interference in Thin Film',
          topics: [
            'Newton\'s rings derivation & numericals',
            'Condition for anti-reflection coating',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Superconductors & Supercapacitors',
          topics: [
            'Meissner effect',
            'Type-I vs Type-II superconductors',
            'Supercapacitors overview',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Engineering Materials & Applications',
          topics: [
            'Core engineering materials & device applications',
          ],
        ),
      ],
    ),
    MuCourseTemplate(
      semester: 1,
      code: 'BSC103',
      name: 'Applied Chemistry',
      modules: [
        MuModuleTemplate(
          moduleName: 'Corrosion & Corrosion Control',
          topics: [
            'Dry (chemical) vs wet (electrochemical) corrosion',
            'Galvanic, concentration cell & pitting corrosion',
            'Factors affecting rate of corrosion',
            'Cathodic protection, galvanizing & tinning',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Polymers',
          topics: [
            'Addition vs condensation polymerization',
            'Thermoplastic vs thermosetting polymers',
            'Average molecular weight & Tg',
            'Conducting & viscoelastic polymers',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Composites',
          topics: [
            'Phases & functions of matrix phases',
            'Glass (GRP) & carbon reinforced (CFRP) composites',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Green Chemistry & Solvents',
          topics: [
            'Green solvents & supercritical fluids (SCFs)',
            'Indigo dye, adipic acid & carbaryl examples',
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
          moduleName: 'Centroid',
          topics: [
            'Centroids of plane laminas (primitive shapes)',
            'Composite area centroid problems',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Equilibrium of Force System & Friction',
          topics: [
            'Equilibrium conditions & free body diagrams',
            'Friction numericals',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Kinematics',
          topics: [
            'Rectilinear & curvilinear motion basics',
            'Kinematics problem practice',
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
          moduleName: 'DC Circuits & Network Theorems',
          topics: [
            'Mesh and nodal analysis',
            'Superposition theorem',
            'Thevenin\'s & Norton\'s theorem',
            'Maximum power transfer theorem',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'AC Circuits',
          topics: [
            'Single-phase RL/RC series AC circuits',
            'Three-phase star & delta relationships',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Single-Phase Transformer',
          topics: [
            'Construction & working principle',
            'Applications & efficiency basics',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Semiconductor Devices',
          topics: [
            'Zener diode voltage regulation',
            'LED applications',
            'BJT as a switch',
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
            'Basic concepts & situational applications',
            'Case studies on communication',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Listening Skills',
          topics: [
            'Listening for details, gist & inference',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Speaking Skills',
          topics: [
            'Monologues, dialogues & functional speaking',
            'Pronunciation, stress, rhythm & intonation',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Reading Skills',
          topics: [
            'Technical comprehension & vocabulary building',
            'Summarization & graphic organizers',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Writing Skills',
          topics: [
            'Coherent paragraph writing & cohesive devices',
            'Letters & complete-block emails',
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
          moduleName: 'Compulsory Trades',
          topics: [
            'Trade 1: Fitting (filing, marking, drilling, tapping)',
            'Trade 2: Hardware and Networking',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Elective Trade (Any 1)',
          topics: [
            'Trade 3: Welding (lap & butt joints)',
            'Trade 4: Plumbing (domestic line & fittings)',
            'Trade 5: Machine Shop (turning job)',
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
            'Operators, expressions, library functions & preprocessor',
            'Data I/O: printf, scanf, getchar, putchar, gets, puts',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Control Structures',
          topics: [
            'Branching: if, if-else, multiway decision',
            'Looping: while, do-while, for',
            'switch, break, continue & goto',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Functions & Parameters',
          topics: [
            'Function prototype, call by value & reference',
            'Recursion (factorial, Fibonacci, etc.)',
            'Storage classes: auto, extern, static, register',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Arrays, Strings & Structures',
          topics: [
            '1D and multidimensional arrays',
            'Strings & functions in string.h',
            'Structures, nested structures & array of structures',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Pointers',
          topics: [
            'Address operator, dereferencing & void pointers',
            'Pointer arithmetic, pointers to pointers & arrays',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Files',
          topics: [
            'Opening, closing, creating, reading & processing files',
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
            'Exact & linear differential equations',
            'Equations reducible to linear & Bernoulli\'s equation',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Higher Order Linear DEs',
          topics: [
            'Constant coefficients (CF & PI)',
            'Method of variation of parameters',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: Beta & Gamma Functions',
          topics: [
            'Beta and Gamma functions & properties',
            'Differentiation under integral sign',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: Multiple Integration-I',
          topics: [
            'Double integrals (Cartesian & polar)',
            'Change of order of integration',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 5: Multiple Integration-II',
          topics: [
            'Triple integrals (Cartesian, cylindrical, spherical)',
            'Area and mass using double integrals',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Numerical Methods',
          topics: [
            'Euler, Modified Euler & Runge-Kutta 4th order',
            'Trapezoidal, Simpson\'s 1/3rd & 3/8th rules',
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
          moduleName: 'Scales & Engineering Curves',
          topics: [
            'Scale drawing problems',
            'Engineering curves on drawing sheet',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Projection of Lines & Planes',
          topics: [
            'Projection of lines',
            'Projection of planes',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Projection of Solids',
          topics: [
            'Prism & cylinder problems',
            'Pyramid & cone problems',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Sections & Development of Surfaces',
          topics: [
            'Sections of solids',
            'Development of lateral surfaces',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Orthographic Projections',
          topics: [
            'Without section (drafting software)',
            'With section (drafting software)',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Isometric Projections',
          topics: [
            'Circular & sloping surface problems (natural & isometric scale)',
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
            'Syntax, variables, data types, operators & I/O',
            'List, tuple, set & dictionary',
            'Syntax transition from C to Python',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 2: Control Flow & Functions',
          topics: [
            'if, elif, else statements',
            'for and while loops',
            'Defining functions, parameters, return & scope',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 3: File Handling, Packaging & Debugging',
          topics: [
            'Reading/writing files & exception handling',
            'Creating modules, packages & executables',
            'Syntax/runtime errors & debugging',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 4: OOP in Python',
          topics: [
            'Classes, objects, attributes, constructors & destructors',
            'Encapsulation, polymorphism & inheritance types',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module 6: Python Libraries',
          topics: [
            'NumPy 1D/2D/3D arrays, slicing & array math',
            'Data inspection & cleaning basics',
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
          moduleName: 'Module I: Introduction',
          topics: [
            'Introduction to data structures & C prerequisites',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module II: Stack',
          topics: [
            'Stack concepts & operations',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module III: Queue',
          topics: [
            'Queue concepts & operations',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module IV: Linked List',
          topics: [
            'Singly, doubly & circular linked lists',
            'Insertion, deletion, update, copy & reverse operations',
            'Stack & Queue using linked list',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module V: Tree',
          topics: [
            'Tree concepts & operations',
          ],
        ),
        MuModuleTemplate(
          moduleName: 'Module VI: Applications of Data Structures',
          topics: [
            'Core applications & problem solving',
          ],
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
