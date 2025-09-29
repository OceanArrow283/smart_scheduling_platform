// V2の書き方では、必要な関数を個別にインポートします
const {onCall} = require("firebase-functions/v2/https");
const {initializeApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");

// 初期化
initializeApp();
const db = getFirestore();

// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
// ★ これが新世代（V2）の、正しい関数の定義方法です
// ★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★★
exports.autoAssignLessons = onCall({
  timeoutSeconds: 300, // タイムアウト
  memory: "1GiB",      // メモリ
}, async (request) => {

  // --- 1. データ収集フェーズ ---
  const {
    unassignedLessons,
    instructors,
    students,
    occupiedSlots,
  } = await fetchData();

  // --- 2. 処理用のデータ構造を準備 ---
  const placementResult = new Map();
  const studentSchedule = createInitialSchedule(occupiedSlots.student);
  
  // --- 3. 配置アルゴリズムの実行 ---
  for (const lesson of unassignedLessons) {
    const studentId = lesson.studentId;
    const subjectId = lesson.subjectId;
    const studentData = students.get(studentId);
    if (!studentData) continue;

    const capableInstructors = filterCapableInstructors(instructors, subjectId);
    const bestPlacement = findBestSlotForLesson(
      lesson, studentData, capableInstructors, occupiedSlots, studentSchedule
    );

    if (bestPlacement) {
      const { dateStr, timeslotId, instructorId } = bestPlacement;
      const lessonDate = new Date(`${dateStr}T12:00:00`); // 仮の時間を設定
      
      placementResult.set(lesson.id, { date: lessonDate, timeslotId, instructorId });
      
      // 埋まったコマとして記録を更新
      const slotKey = `${dateStr}_${timeslotId}`;
      if (!occupiedSlots.instructor.has(slotKey)) occupiedSlots.instructor.set(slotKey, new Map());
      const instructorMap = occupiedSlots.instructor.get(slotKey);
      const currentCount = instructorMap.get(instructorId) || 0;
      instructorMap.set(instructorId, currentCount + 1);

      if (!occupiedSlots.student.has(slotKey)) occupiedSlots.student.set(slotKey, new Set());
      occupiedSlots.student.get(slotKey).add(studentId);

      if (!studentSchedule[studentId]) studentSchedule[studentId] = {};
      if (!studentSchedule[studentId][dateStr]) studentSchedule[studentId][dateStr] = [];
      studentSchedule[studentId][dateStr].push(timeslotId);
    }
  }

  // --- 4. Firestoreへの書き込み ---
  const batch = db.batch();
  for (const [lessonId, placement] of placementResult.entries()) {
    const lessonRef = db.collection("lessons").doc(lessonId);
    batch.update(lessonRef, {
      "date": Timestamp.fromDate(placement.date),
      "timeslotId": placement.timeslotId,
      "instructorId": placement.instructorId,
    });
  }
  await batch.commit();

  return {
    totalUnassigned: unassignedLessons.length,
    assignedCount: placementResult.size,
    remainingUnassigned: unassignedLessons.length - placementResult.size,
  };
});


// --- ここから下はヘルパー関数（変更点は軽微） ---

async function fetchData() {
    const unassignedLessonsSnap = await db.collection("lessons").where("date", "==", null).get();
    const unassignedLessons = unassignedLessonsSnap.docs.map((doc) => ({id: doc.id, ...doc.data()}));
    
    const instructorsSnap = await db.collection("instructors").get();
    const instructors = new Map();
    for (const doc of instructorsSnap.docs) {
        const availabilitySnap = await db.collection("availabilities").where("userId", "==", doc.id).limit(1).get();
        const dailySlots = {};
        if (!availabilitySnap.empty) {
            const dailySlotsSnap = await availabilitySnap.docs[0].ref.collection("daily_slots").get();
            dailySlotsSnap.forEach((slotDoc) => {
                dailySlots[slotDoc.id] = slotDoc.data().availableSlotIds;
            });
        }
        instructors.set(doc.id, { id: doc.id, ...doc.data(), availabilities: dailySlots });
    }

    const studentsSnap = await db.collection("students").get();
    const students = new Map();
    for (const doc of studentsSnap.docs) {
        const availabilitySnap = await db.collection("availabilities").where("userId", "==", doc.id).limit(1).get();
        const dailySlots = {};
        if (!availabilitySnap.empty) {
            const dailySlotsSnap = await availabilitySnap.docs[0].ref.collection("daily_slots").get();
            dailySlotsSnap.forEach((slotDoc) => {
                dailySlots[slotDoc.id] = slotDoc.data().availableSlotIds;
            });
        }
        students.set(doc.id, { id: doc.id, ...doc.data(), availabilities: dailySlots });
    }

    const assignedLessonsSnap = await db.collection("lessons").where("date", "!=", null).get();
    const occupiedSlots = { instructor: new Map(), student: new Map() };
    assignedLessonsSnap.forEach((doc) => {
        const lesson = doc.data();
        if(lesson.date && lesson.timeslotId){
            const dateStr = lesson.date.toDate().toISOString().split("T")[0];
            const key = `${dateStr}_${lesson.timeslotId}`;
            
            if (!occupiedSlots.instructor.has(key)) occupiedSlots.instructor.set(key, new Map());
            const instructorMap = occupiedSlots.instructor.get(key);
            const count = instructorMap.get(lesson.instructorId) || 0;
            instructorMap.set(lesson.instructorId, count + 1);

            if (!occupiedSlots.student.has(key)) occupiedSlots.student.set(key, new Set());
            occupiedSlots.student.get(key).add(lesson.studentId);
        }
    });

    return { unassignedLessons, instructors, students, occupiedSlots };
}

function findBestSlotForLesson(lesson, studentData, capableInstructors, occupiedSlots, studentSchedule) {
    let bestPlacement = null;
    let maxScore = -1;
    if (!studentData.availabilities) return null;

    for (const dateStr in studentData.availabilities) {
        for (const timeslotId of studentData.availabilities[dateStr]) {
            const slotKey = `${dateStr}_${timeslotId}`;
            if (occupiedSlots.student.get(slotKey)?.has(studentData.id)) continue;
            
            for (const instructor of capableInstructors) {
                const instructorId = instructor.id;
                if (!instructor.availabilities[dateStr]?.includes(timeslotId)) continue;
                
                const studentCount = occupiedSlots.instructor.get(slotKey)?.get(instructorId) || 0;
                if (studentCount >= 2) continue;

                let score = 0;
                if (studentCount === 1) {
                    score += 100;
                }

                if (score > maxScore) {
                    maxScore = score;
                    bestPlacement = { dateStr, timeslotId, instructorId };
                }
            }
        }
    }
    return bestPlacement;
}

function createInitialSchedule(studentOccupiedSlots) {
    const schedule = {};
    for (const [key, studentSet] of studentOccupiedSlots.entries()) {
        const [dateStr, timeslotId] = key.split("_");
        for (const studentId of studentSet) {
            if (!schedule[studentId]) schedule[studentId] = {};
            if (!schedule[studentId][dateStr]) schedule[studentId][dateStr] = [];
            schedule[studentId][dateStr].push(timeslotId);
        }
    }
    return schedule;
}

function filterCapableInstructors(instructors, subjectId) {
    const capable = [];
    for (const [id, data] of instructors.entries()) {
        if (data.teachableSubjectIds?.includes(subjectId)) {
            capable.push(data);
        }
    }
    return capable;
}